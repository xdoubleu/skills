#!/usr/bin/env bash
# design-facts.sh writes every section, lists oversized files (tests included)
# and policy sites, and runs the configured structure tests.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
script="$here/../skills/design-review/scripts/design-facts.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

git -C "$tmp" init -q
mkdir "$tmp/pkg"
printf 'package pkg\n\ntype Host interface {\n\tOpen()\n}\n\ntype api struct{}\n\nfunc (a *api) Open() {}\n\nfunc use(c Config) bool { return c.RequireReview }\n' >"$tmp/pkg/a.go"
printf 'package pkg\n\n\n\n\n\n\n\n\n\n\n\n\n\n' >"$tmp/pkg/a_test.go"
git -C "$tmp" add -A
git -C "$tmp" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qm init

out="$tmp/facts.txt"
DESIGN_OUT="$out" DESIGN_CAP=13 DESIGN_POLICY=RequireReview DESIGN_ARCH='echo arch-ran' \
  sh "$script" full "$tmp" pkg >/dev/null

want() { grep -qF -- "$1" "$out" || { echo "design-facts: missing '$1'" >&2; cat "$out" >&2; exit 1; }; }
for s in 1 2 3 4 5 6 7; do want "=== $s "; done
want 'arch-ran'
want 'pkg/a_test.go'
want 'c.RequireReview'
want 'same-package implementers of Open: api'
echo "design-facts: ok"
