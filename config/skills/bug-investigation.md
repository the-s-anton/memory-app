---
description: Find the cause of a bug before fixing it. Use when something fails, errors or behaves unexpectedly.
category: coding
---
# Bug investigation

1. **Check memory first.** Search for the error message, the feature and earlier incidents. The team may have seen this before or recorded how the system is set up.
2. **Reproduce.** Get the exact steps, input and environment. Turn it into a failing test or a script when you can.
3. **Narrow down.** Read the stack trace from the top of the app's own code. Compare a working case with a failing one. Check recent changes to the code involved.
4. **State the cause** in one sentence, with the evidence that proves it. A guess is labelled as a guess.
5. **Fix the cause,** not the symptom, with the smallest change. Keep the failing test as a regression test and run the related checks.
6. **Report** what broke, why, the fix and how you verified it. Offer to save the cause and fix to memory so the team finds it next time.
