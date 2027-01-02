#!/usr/bin/env bash
# Tests for the doc-budgets scripts. Usage: bash tests/run.sh
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp" && git init -q . && mkdir -p .claude docs
cat > .claude/doc-budgets.json <<'J'
{"budgets":[{"glob":"docs/big-*.md","maxLines":10},{"glob":"*.md","maxLines":3}],
 "pathCheck":["*.md"],"pathIgnore":["ignored/path.txt"]}
J
pass=0; failn=0
check() { # name expected-status cmd...
  local n=$1 want=$2; shift 2
  "$@" >/dev/null 2>&1; local got=$?
  if [ "$got" = "$want" ]; then pass=$((pass+1)); else failn=$((failn+1)); echo "FAIL $n: want $want got $got"; fi
}
printf 'a\nb\nc\n' > ok.md
printf 'a\nb\nc\nd\n' > long.md
seq 1 8 > docs/big-x.md
seq 1 11 > docs/big-y.md
check within-budget 0 "$here/scripts/lint_docs.sh" ok.md
check over-budget 1 "$here/scripts/lint_docs.sh" long.md
check first-match-wins 0 "$here/scripts/lint_docs.sh" docs/big-x.md
check first-match-over 1 "$here/scripts/lint_docs.sh" docs/big-y.md
check unmatched-ignored 0 "$here/scripts/lint_docs.sh" .claude/doc-budgets.json
check no-config 0 "$here/scripts/lint_docs.sh" --config nope.json ok.md
printf 'see `docs/big-x.md`\n' > refs.md
check path-exists 0 "$here/scripts/lint_doc_paths.sh" refs.md
printf 'see `docs/missing.md`\n' > refs.md
check path-missing 1 "$here/scripts/lint_doc_paths.sh" refs.md
printf 'see `ignored/path.txt` `http://x/y` `a/<b>`\n' > refs.md
check path-ignored 0 "$here/scripts/lint_doc_paths.sh" refs.md
hook() { echo "{\"tool_input\":{\"file_path\":\"$1\"}}" | CLAUDE_PROJECT_DIR="$tmp" "$here/scripts/post-edit-lint-docs.sh"; }
check hook-ok 0 hook "$tmp/ok.md"
check hook-over 2 hook "$tmp/long.md"
# A session in a non-git parent folder: the nested repo's config applies, the parent is never scanned.
parent=$(mktemp -d); trap 'rm -rf "$tmp" "$parent"' EXIT
mkdir -p "$parent/repo/.agents" "$parent/bin"; git init -q "$parent/repo"
echo '{"budgets":[{"glob":"*.md","maxLines":3}]}' > "$parent/repo/.agents/doc-budgets.json"
cp ok.md long.md "$parent/repo/"; cp long.md "$parent/CLAUDE.md"
printf '#!/bin/sh\ntouch "%s/scanned"\n' "$parent" > "$parent/bin/find"; chmod +x "$parent/bin/find"
parent_hook() { echo "{\"tool_input\":{\"file_path\":\"$1\"}}" | PATH="$parent/bin:$PATH" CLAUDE_PROJECT_DIR="$parent" "$here/scripts/post-edit-lint-docs.sh"; }
check hook-parent-ok 0 parent_hook "$parent/repo/ok.md"
check hook-parent-over 2 parent_hook "$parent/repo/long.md"
check hook-parent-relative 2 parent_hook repo/long.md
check hook-outside-repo 0 parent_hook "$parent/CLAUDE.md"
check hook-parent-not-scanned 1 test -e "$parent/scanned"
check hook-no-path 0 bash -c "echo '{}' | '$here/scripts/post-edit-lint-docs.sh'"
# Word budgets, banned files, unique numbers, comment blocks.
cat > .claude/doc-budgets.json <<'J'
{"budgets":[{"glob":"w-*.md","maxWords":5},{"glob":"both-*.md","maxLines":2,"maxWords":50}],
 "bannedFiles":[{"glob":"docs/spec-*.md","message":"record it in an ADR"}],
 "uniqueNumbered":["docs/adr-*.md"],
 "commentBlocks":{"maxLines":3,"globs":["*.code"]},
 "pathCheck":["p-*.md"],"pathIgnore":["ignored/path.txt"]}
J
echo one two three four five > w-ok.md
echo one two three four five six > w-long.md
check words-ok 0 "$here/scripts/lint_docs.sh" w-ok.md
check words-over 1 "$here/scripts/lint_docs.sh" w-long.md
printf 'a\nb\nc\n' > both-x.md
check lines-only-when-set 1 "$here/scripts/lint_docs.sh" both-x.md
echo x > docs/spec-a.md
check banned-file 1 "$here/scripts/lint_docs.sh" docs/spec-a.md
check banned-other-ok 0 "$here/scripts/lint_docs.sh" ok.md
echo x > docs/adr-0001-a.md; echo x > docs/adr-0002-b.md
check unique-ok 0 "$here/scripts/lint_docs.sh" docs/adr-0001-a.md
echo x > docs/adr-0001-c.md
check unique-dup 1 "$here/scripts/lint_docs.sh" docs/adr-0001-a.md
check unique-dup-other-file-unmatched 0 "$here/scripts/lint_docs.sh" ok.md
rm docs/adr-0001-c.md docs/spec-a.md
git add -A >/dev/null && git -c user.email=t@t -c user.name=t commit -qm base
printf '# one\n# two\n# three\ncode\n' > a.code
check comment-block-ok 0 env BASE_REF=HEAD "$here/scripts/lint_docs.sh" a.code
printf 'x\n# one\n# two\n# three\n# four\ncode\n' > a.code
check comment-block-untracked-long 1 env BASE_REF=HEAD "$here/scripts/lint_docs.sh" a.code
printf '#!/bin/sh\n# one\n# two\n# three\n' > a.code
check comment-shebang-not-counted 0 env BASE_REF=HEAD "$here/scripts/lint_docs.sh" a.code
printf '# a\n# b\n# c\n# d\n# e\n' > old.code
git add old.code >/dev/null && git -c user.email=t@t -c user.name=t commit -qm old
check comment-block-existing-ok 0 env BASE_REF=HEAD "$here/scripts/lint_docs.sh" old.code
check comment-block-vs-old-base 1 env BASE_REF=HEAD~1 "$here/scripts/lint_docs.sh" old.code
printf '# a\n# b\n# c\n# d\n# e\nmore\n' > old.code
check comment-block-edit-unchanged 0 env BASE_REF=HEAD "$here/scripts/lint_docs.sh" old.code
printf 'x\n# a\n# b\n# c\n# d\n# e\nmore\n' > old.code
check comment-block-no-base 0 env BASE_REF=nonexistent "$here/scripts/lint_docs.sh" old.code

# Path accuracy.
mkdir -p sub/deep src; echo x > sub/deep/file.go; echo x > src/m.go; echo x > src/n.go
printf 'ignored-dir/\n' > .gitignore; mkdir ignored-dir; echo x > ignored-dir/z.txt
git add -A >/dev/null
pcheck() { printf '%s\n' "$1" > p-doc.md; "$here/scripts/lint_doc_paths.sh" p-doc.md; }
check path-fenced-skipped 0 pcheck $'```\n`src/nope.go`\n```'
check path-brace-ok 0 pcheck 'see `src/{m,n}.go`'
check path-brace-missing 1 pcheck 'see `src/{m,q}.go`'
check path-gitignored-ok 0 pcheck 'see `ignored-dir/z.txt`'
check path-suffix-ok 0 pcheck 'see `deep/file.go`'
check path-unknown-top-skipped 0 pcheck 'see `nowhere/thing`'
check path-known-ext-checked 1 pcheck 'see `nowhere/thing.go`'
check path-known-top-checked 1 pcheck 'see `src/nothing`'
check path-historical-marker 0 pcheck 'see `src/gone.go` <!-- historical -->'
check path-affects-historical 0 pcheck '- Affects (historical): `src/gone.go`'
check path-bare-off 0 pcheck 'see `gone.go`'
echo '{"pathCheck":["p-*.md"],"pathBareNames":true}' > .claude/doc-budgets.json
check path-bare-on-missing 1 pcheck 'see `gone.go`'
check path-bare-on-suffix 0 pcheck 'see `m.go`'
mkdir -p "$tmp/bare" && (cd "$tmp/bare" && git init -q .) && printf "a\nb\nc\nd\n" > "$tmp/bare/long.md"
check hook-no-config 0 bash -c "echo '{\"tool_input\":{\"file_path\":\"$tmp/bare/long.md\"}}' | CLAUDE_PROJECT_DIR=$tmp/bare $here/scripts/post-edit-lint-docs.sh"
# Built-in defaults: no config needed for instruction files.
rm -f .claude/doc-budgets.json
seq 1 150 > AGENTS.md; check default-agents-ok 0 "$here/scripts/lint_docs.sh" AGENTS.md
seq 1 151 > AGENTS.md; check default-agents-over 1 "$here/scripts/lint_docs.sh" AGENTS.md
mkdir -p mod; seq 1 151 > mod/AGENTS.md; check default-nested-over 1 "$here/scripts/lint_docs.sh" mod/AGENTS.md
printf 'see `src/gone.go`\n' > AGENTS.md; check default-pathcheck 1 "$here/scripts/lint_doc_paths.sh" AGENTS.md
mkdir -p .agents; echo '{"budgets":[{"glob":"AGENTS.md","maxLines":1}]}' > .agents/doc-budgets.json
printf 'a\nb\n' > AGENTS.md; check agents-dir-config 1 "$here/scripts/lint_docs.sh" AGENTS.md
rm -r .agents
printf 'build/\n' > mod/.gitignore; printf 'see `build/out.js`\n' > mod/AGENTS.md
check path-doc-relative-ignored 0 "$here/scripts/lint_doc_paths.sh" mod/AGENTS.md
# Doc pointers in code comments (default on).
printf 'x := 1 // see docs/engineering/web.md\n' > ref.go; check comment-doc-ref 1 "$here/scripts/lint_docs.sh" ref.go
printf '# per adr-0042\n' > ref.sh; check comment-adr-ref 1 "$here/scripts/lint_docs.sh" ref.sh
printf ' * Hidden constraint (docs/x.md).\n' > ref.ts; check comment-block-ref 1 "$here/scripts/lint_docs.sh" ref.ts
printf 'echo "publish first (docs/x.md)"\n' > ok-str.sh; check string-doc-ref-ok 0 "$here/scripts/lint_docs.sh" ok-str.sh
printf '// https://example.com/docs/guide.md\n' > ok-url.go; check url-doc-ref-ok 0 "$here/scripts/lint_docs.sh" ok-url.go
printf 'see docs/x.md\n' > ok-ref.md; check markdown-doc-ref-ok 0 "$here/scripts/lint_docs.sh" ok-ref.md
mkdir -p .agents; echo '{"commentDocRefs":false}' > .agents/doc-budgets.json
check comment-doc-ref-off 0 "$here/scripts/lint_docs.sh" ref.go
rm -r .agents
echo "doc-budgets tests: $pass passed, $failn failed"
[ "$failn" -eq 0 ]
