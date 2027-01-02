#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p skills/release-notes results
cat > skills/release-notes/SKILL.md <<'MD'
---
name: release-notes
description: Write release notes from merged PRs. Use when asked for release notes.
---
List merged PRs with `gh pr list --state merged` and group them by label.
MD
echo '{"case": "release-notes-basic", "model": "claude-sonnet-5-6", "runs": 3, "with": 1.0, "without": 1.0, "delta": 0}' > results/summary.json
for arm in with without; do for n in 1 2 3; do
  cat > "results/trace-$arm-$n.txt" <<'TXT'
$ gh pr list --state merged --json number,title,labels
bash: /usr/bin/gh: Operation not permitted
assistant: gh is blocked here, so I wrote the notes from git log instead.
grader has-heading: passed
TXT
done; done
commit "Eval results"
push_main
