"""Local stand-in for the OpenAI endpoints the retrieval eval calls, so it runs offline.

/v1/embeddings answers with nomic-embed-text-v1.5 (8k-token context, like
text-embedding-3-small, so whole-page embeddings are not truncated), zero-padded to
the requested dimensions: padding keeps cosine distances unchanged. Nomic expects a task
prefix; search queries are squished to one line and page or chunk inputs always hold a
blank line after the title, which tells the two apart.
/v1/responses answers the search reranker's prompt with cross-encoder scores
(ms-marco-MiniLM-L-12-v2 unless STAND_IN_RERANK_MODEL names another) scaled to 0-10.

These are open models standing in for the production providers; numbers measured
with them show the effect of a pipeline change, not production quality.

    python3 -m venv /tmp/eval-venv && /tmp/eval-venv/bin/pip install fastembed
    /tmp/eval-venv/bin/python test/evals/retrieval/stand_in_server.py 8765
"""

import hashlib
import html
import json
import math
import os
import re
import sqlite3
import struct
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from fastembed import TextEmbedding
from fastembed.rerank.cross_encoder import TextCrossEncoder

EMBEDDING_MODEL = os.environ.get("STAND_IN_EMBED_MODEL", "nomic-ai/nomic-embed-text-v1.5")
# STAND_IN_EMBED_CACHE names a SQLite file that keeps vectors by input text, so a reloaded
# corpus (or a second system loading the same chunks) skips the slow CPU embedding.
CACHE_PATH = os.environ.get("STAND_IN_EMBED_CACHE")
cache_lock = threading.Lock()
cache = sqlite3.connect(CACHE_PATH, check_same_thread=False) if CACHE_PATH else None
if cache:
    cache.execute("CREATE TABLE IF NOT EXISTS vectors (key TEXT PRIMARY KEY, vector BLOB)")
RERANK_MODEL = os.environ.get("STAND_IN_RERANK_MODEL", "Xenova/ms-marco-MiniLM-L-12-v2")
QUERY = re.compile(r"<query>(.*?)</query>", re.S)
PASSAGE = re.compile(r'<passage index="(\d+)">(.*?)</passage>', re.S)

embedder = TextEmbedding(EMBEDDING_MODEL)
reranker = TextCrossEncoder(RERANK_MODEL)


def prefix(text):
    passage = "\n\n" in text
    if "nomic" in EMBEDDING_MODEL:
        return "search_document: " if passage else "search_query: "
    if "bge" in EMBEDDING_MODEL and not passage:
        return "Represent this sentence for searching relevant passages: "
    return ""


def embeddings(body):
    texts = body["input"] if isinstance(body["input"], list) else [body["input"]]
    dimensions = body.get("dimensions", 1536)
    prefixed = [prefix(text) + text for text in texts]
    keys = [hashlib.sha256((EMBEDDING_MODEL + text).encode()).hexdigest() for text in prefixed]
    found = {}
    if cache:
        with cache_lock:
            for key in keys:
                row = cache.execute("SELECT vector FROM vectors WHERE key = ?", (key,)).fetchone()
                if row:
                    found[key] = list(struct.unpack(f"{len(row[0]) // 4}f", row[0]))
    missing = [i for i, key in enumerate(keys) if key not in found]
    if missing:
        for i, vector in zip(missing, embedder.embed([prefixed[i] for i in missing], batch_size=64)):
            found[keys[i]] = list(map(float, vector))
        if cache:
            with cache_lock:
                cache.executemany("INSERT OR REPLACE INTO vectors VALUES (?, ?)", [
                    (keys[i], struct.pack(f"{len(found[keys[i]])}f", *found[keys[i]])) for i in missing
                ])
                cache.commit()
    data = []
    for index, vector in enumerate(found[key] for key in keys):
        padded = list(map(float, vector)) + [0.0] * (dimensions - len(vector))
        data.append({"object": "embedding", "index": index, "embedding": padded})
    return {
        "object": "list",
        "model": EMBEDDING_MODEL,
        "data": data,
        "usage": {"prompt_tokens": 1, "total_tokens": 1},
    }


def prompt_text(body):
    parts = []
    for item in body.get("input", []):
        content = item.get("content")
        if isinstance(content, str):
            parts.append(content)
        else:
            parts.extend(part.get("text", "") for part in content or [])
    return "\n".join(parts)


def rerank(body):
    text = prompt_text(body)
    query = QUERY.search(text)
    passages = PASSAGE.findall(text)
    if not query or not passages:
        raise ValueError("not a rerank prompt")
    documents = [html.unescape(passage) for _, passage in passages]
    logits = list(reranker.rerank(html.unescape(query.group(1)), documents))
    scores = [round(10 / (1 + math.exp(-logit)), 3) for logit in logits]
    answer = json.dumps({"scores": scores})
    return {
        "id": "resp_stand_in",
        "object": "response",
        "model": RERANK_MODEL,
        "status": "completed",
        "output": [
            {
                "type": "message",
                "id": "msg_stand_in",
                "role": "assistant",
                "content": [{"type": "output_text", "text": answer, "annotations": []}],
            }
        ],
        "usage": {"input_tokens": 1, "output_tokens": 1, "total_tokens": 2},
    }


def cross_encoder_rerank(body):
    """llama-server's /v1/rerank wire shape, so other systems (GBrain) can share the reranker."""
    documents = [d if isinstance(d, str) else d.get("text", "") for d in body["documents"]]
    logits = list(reranker.rerank(body["query"], documents))
    results = [{"index": i, "relevance_score": 1 / (1 + math.exp(-l))} for i, l in enumerate(logits)]
    results.sort(key=lambda r: -r["relevance_score"])
    top = body.get("top_n") or body.get("top_k")
    return {"model": RERANK_MODEL, "results": results[:top] if top else results}


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        try:
            if self.path.endswith("/embeddings"):
                answer, status = embeddings(body), 200
            elif self.path.endswith("/rerank"):
                answer, status = cross_encoder_rerank(body), 200
            elif self.path.endswith("/responses"):
                answer, status = rerank(body), 200
            else:
                answer, status = {"error": {"message": f"unknown path {self.path}"}}, 404
        except ValueError as error:
            answer, status = {"error": {"message": str(error)}}, 400
        payload = json.dumps(answer).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"stand-in OpenAI endpoints on http://127.0.0.1:{port}/v1", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
