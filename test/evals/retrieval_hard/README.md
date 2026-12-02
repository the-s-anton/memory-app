# Harder retrieval eval

The first eval (`../retrieval`) scores 1.00 live, so it can no longer tell changes apart. This
set is generated (`generate.py`, seeded) to look like a real company account at moderate scale:
628 pages (140 companies, 366 people, 46 projects, 84 near-identical dated meeting notes, 10
long pages) and 209 questions in eleven kinds.

| kind | what makes it hard |
| --- | --- |
| confusable | two people with near-identical names (Shah / Sharma) at different companies |
| attribute | a person found by a detail (hobby) plus their company, not by name |
| identifier | a purchase-order number only |
| typo | first and last name both misspelled inside a question |
| moved | a person who changed companies, asked by old and new company |
| codename | a project known by a codename that appears only in its body |
| dated | one of 84 weekly notes that differ mainly by date |
| buried | one sentence deep in a 2,500-word page |
| multihop | needs the company page (renewal date, city) and the person page (hobby): both must be in the top 5 |
| aggregate | every customer in a city must be in the top 5 |
| timeline | which of 30 look-alike projects had an event in a month: every project has that event and some line in that month, but only one has both on one line |

`all: true` questions rank at their last answer page, less any answers past five (six answers
in the top six count as found). Run it exactly like the first eval:

    EVAL_SET=retrieval_hard EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 \
      MEMORY_RERANK_MODEL=gpt-6-luna bin/rails test test/evals/retrieval_eval.rb

On a deployed app, with production models and per-stage timings (with and without the reranker):

    fly console -a <app> --vm-memory 1024 -C "bin/rails runner test/evals/live_retrieval_eval.rb"

Regenerate with `python3 generate.py .` (needs pyyaml). Results live in the tech plan's
Search section.
