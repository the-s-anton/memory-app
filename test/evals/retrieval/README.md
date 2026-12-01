# Retrieval eval

Measures how well `Memory.search` finds the page that answers a question, so every
search change is judged by numbers. It is not part of `bin/ci`.

- `corpus.yml`: a fictional team's memory, 24 hand-written pages; six are long
  (several chunks) with facts buried mid-page.
- `distractors.yml`: 143 generated pages (people, customers, vendors, meeting notes,
  policies, projects) with near-misses, from `generate_distractors.py` (seeded; needs
  `pip install pyyaml`, writes to stdout).
- `questions.yml`: 50 questions, each with the pages that answer it. Kinds: `buried`
  (a fact deep in a long page, without naming the page), `paraphrase` (few shared
  words), `lookup` (names the subject).

**R@5** is the share of questions with an answering page in the top five results;
**MRR** is the mean of 1 / rank of the first answering page (0 when it is not in the
ten results).

## Running it

Offline, with open models standing in for OpenAI (`stand_in_server.py`: nomic-embed-text-v1.5
embeddings, ms-marco-MiniLM-L-12 cross-encoder scores for the reranker; set
`STAND_IN_RERANK_MODEL` to try another fastembed cross-encoder):

    python3 -m venv /tmp/eval-venv && /tmp/eval-venv/bin/pip install fastembed
    /tmp/eval-venv/bin/python test/evals/retrieval/stand_in_server.py 8765 &
    EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 bin/rails test test/evals/retrieval_eval.rb

Against the production providers (costs a few cents; the corpus is fictional):

    OPENAI_API_KEY=... MEMORY_RERANK_MODEL=gpt-4.1-mini bin/rails test test/evals/retrieval_eval.rb

Reranking is off in the test environment unless `MEMORY_RERANK_MODEL` is set. Stand-in
numbers show whether a pipeline change helps; only a live run measures production quality.

## Results

See the dated table under Search in `docs/plans/memory-v1-tech-plan.md`.
