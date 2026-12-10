# Coding guidance for small-context models (qwen4:latest and similar)

If you are driving this project with a small-context model (qwen4:latest returns HTTP 422 "empty
response" once the conversation grows), work **little by little**:

- One task per session, ideally one commit per task. Commit before starting the next; the commit
  message is the prompt, so a committed state is always a safe restore point.
- Read the fewest files possible: grep for the symbol, view the one function. Never load whole large
  files (run_summary.gd, main.gd, shop_menu.gd are all big).
- Keep each reply short: plan in 3-5 bullets, then edit, then run the smallest test that covers the
  change. The full unit suite takes ~9 min, so for data/logic run only the file you touched:
  `godot --headless -s res://tests/run_tests.gd -- --only=meta` (any part of the file name); use
  `dev.gd -- scenario <name>` for UI flows. Full `dev.gd -- ci` (~17 min) only at the very end of a task.
- If a reply comes back empty or truncated, restart the session and resume from the last commit, not
  from mid-edit state.
- Prefer scripted edits (a small python file in session_work/ applied with `py`) over hand edits for
  multi-hunk changes; verify with `git diff` after every edit.
- Do not hold more than ~2 open edits in mind at once; finish and diff each one before the next.
