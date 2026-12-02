# Scale eval

The hard eval's 598 pages and 189 questions (`../retrieval_hard`) inside a large corpus of
distractor pages, spread over several accounts, to measure retrieval quality and latency at
realistic volume. Distractors look like the hard eval's pages (the same name pools, industries,
teams and document shapes) but never answer its questions: no shared title, purchase order,
codename, meeting day or aggregate-question city.

    python3 test/evals/retrieval_scale/generate_haystack.py /tmp/scale main 20000 1
    for i in 2 3 4 5; do python3 test/evals/retrieval_scale/generate_haystack.py /tmp/scale tenant$i 5000 $i; done
    STAND_IN_EMBED_MODEL=BAAI/bge-small-en-v1.5 STAND_IN_EMBED_CACHE=/tmp/scale/embed-cache.sqlite \
      /tmp/eval-venv/bin/python test/evals/retrieval/stand_in_server.py 8765
    EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 MEMORY_RERANK_MODEL=gpt-6-luna \
      bin/rails runner test/evals/scale_eval.rb load    # once; about an hour on 4 CPUs
    EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 MEMORY_RERANK_MODEL=gpt-6-luna \
      RAILS_MAX_THREADS=8 bin/rails runner test/evals/scale_eval.rb score

That is about 40,600 pages and 100k chunks in the development database: 20,600 in the
eval's account and 5,000 in each of four others, which share the chunk index. `score` prints
recall@5 and MRR per question kind with and without the reranker, per-search latency, and
throughput with several concurrent searches. bge-small stands in for the embedding model here
because it embeds about four times faster on CPU than nomic; compare runs on the same model.
