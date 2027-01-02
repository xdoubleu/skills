---
name: plan
description: Write a short plan of the work to a review file and stop until the user says to start. Use when the user asks for a plan ("plan this", "make a plan first", "what's your plan", "plan before you change anything"), not for every request.
---

1. Read what you need to plan well — the repo, docs and decision log, existing services and what CI already produces. Check the actual config before repeating what a doc claims; an existing answer or tool wins. Change nothing.
2. Pick the file: `plan-for-review.md` in the session scratchpad directory if the host gives one, else in `${TMPDIR:-/tmp}/agent-plans/<repo-or-folder-name>/` (create it). Overwrite an earlier plan there.
3. Write a `# Title`, then about 25 short Markdown lines (more only if other instructions need it): goal, steps, files touched, risks, open questions. No tables.
4. Reply in one sentence that gives the file's absolute path. Don't repeat the plan in chat; the user reads and comments on the file.
5. Change nothing else until the user tells you to start. When they comment, read the old version next to the new, update the same file, name what fell out, and reply in one sentence again.
