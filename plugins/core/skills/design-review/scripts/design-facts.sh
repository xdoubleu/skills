#!/bin/sh
# design-facts.sh - collect every measurement a design review needs into ONE file.
# usage: design-facts.sh diff [REPO]          review the change since the merge-base
#        design-facts.sh full REPO AREA...    review areas (dirs) as they stand
# env (from .agents/repo.json design.*):
#   DESIGN_EXEMPLAR  adapter package dir showing the port pattern
#   DESIGN_LINT      design lint command run in each Go module, "./..." appended (e.g. "golangci-lint run")
#   DESIGN_LINT_TS   design lint command run from the repo root for TS (optional)
#   DESIGN_ARCH      structure-test command run from the repo root, e.g. type size (optional)
#   DESIGN_POLICY    regex of raw policy names (e.g. "RequireReview|NoAutoMerge|reviewerFor")
#   DESIGN_CAP       file line cap (default 400)
#   DESIGN_OUT       output file (default ${TMPDIR:-/tmp}/design-facts.txt)
# Tests are in scope everywhere. Read-only: git, grep, wc and the linters.
set -u
mode=${1:-diff}; repo=${2:-.}
if [ $# -ge 2 ]; then shift 2; else shift $#; fi
cap=${DESIGN_CAP:-400}; ex=${DESIGN_EXEMPLAR:-}; policy=${DESIGN_POLICY:-}
lint=${DESIGN_LINT:-}; lintts=${DESIGN_LINT_TS:-}; arch=${DESIGN_ARCH:-}
base_ref=$(git -C "$repo" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
out=${DESIGN_OUT:-${TMPDIR:-/tmp}/design-facts.txt}
cd "$repo" || exit 2
sec() { printf '\n=== %s ===\n' "$1"; }
{
printf 'design-facts mode=%s repo=%s head=%s\n' "$mode" "$(pwd)" "$(git rev-parse --short HEAD)"

sec "1 SCOPE"
if [ "$mode" = diff ]; then
  base=$(git merge-base "$base_ref" HEAD 2>/dev/null || git rev-parse HEAD)
  echo "base=$base (merge-base with $base_ref; uncommitted and untracked included)"
  git diff --stat "$base"
  git ls-files --others --exclude-standard | sed 's/^/untracked: /'
  pkgs=$( { git diff --name-only "$base"; git ls-files --others --exclude-standard; } \
          | grep -E '\.(go|ts|tsx)$' | xargs -n1 dirname 2>/dev/null | sort -u )
else
  pkgs=$(for a in "$@"; do find "$a" \( -name '*.go' -o -name '*.ts' -o -name '*.tsx' \) ! -path '*/gen/*' ! -path '*/node_modules/*' -exec dirname {} \; ; done | sort -u)
fi
echo "dirs in scope (tests included):"; for p in $pkgs; do echo "  $p"; done

sec "2 DESIGN LINT (linter-enforced rules; the reviewer does not re-judge these)"
quiet=; case $lint in *golangci-lint*) quiet=--output.text.print-issued-lines=false ;; esac
if [ -n "$lint" ]; then
  for m in $(for p in $pkgs; do d=$p; while [ "$d" != . ] && [ ! -f "$d/go.mod" ]; do d=$(dirname "$d"); done; [ -f "$d/go.mod" ] && echo "$d"; done | sort -u); do
    echo "-- go module $m"; (cd "$m" && sh -c "$lint $quiet ./..." 2>&1 | grep -v '^level=' | sed "s#^\(\.\./\)*[^ :]*/\($m/\)#\2#")
  done
else echo "-- DESIGN_LINT not set"; fi
if [ -n "$lintts" ]; then echo "-- ts"; sh -c "$lintts" 2>&1 | tail -n 200; fi
if [ -n "$arch" ]; then echo "-- structure tests"; sh -c "$arch" 2>&1 | tail -n 200; fi

sec "3 SIZES: every source file over $cap lines, repo-wide (fix-now backlog), production then tests"
all=$(git ls-files '*.go' '*.ts' '*.tsx' ':!*/gen/*' ':!gen/*' ':!*node_modules*')
echo "-- production"; echo "$all" | grep -v -E '_test\.go$|\.test\.tsx?$|__tests__/' | xargs wc -l | grep -v ' total$' | awk -v c="$cap" '$1>c' | sort -rn
echo "-- tests"; echo "$all" | grep -E '_test\.go$|\.test\.tsx?$|__tests__/' | xargs wc -l | grep -v ' total$' | awk -v c="$cap" '$1>c' | sort -rn
echo "-- every source file in scope"
for p in $pkgs; do for f in "$p"/*.go "$p"/*.ts "$p"/*.tsx; do [ -f "$f" ] && echo "$f"; done; done | xargs wc -l 2>/dev/null | grep -v ' total$' | sort -rn

sec "4 POLICY SITES ('=' lines name the enclosing func). Classify: OUTCOME | MAPPING | STORAGE/TRANSPORT | TEST"
if [ -n "$policy" ]; then
  git grep -n -p -w -E "($policy)" -- '*.go' '*.ts' '*.tsx' ':!*/gen/*' ':!gen/*' | grep -v '^--$'
else echo "DESIGN_POLICY not set"; fi

sec "5 PLATFORMS AND INTERFACES IN SCOPE (judgement input for 'behind a port')"
for p in $pkgs; do
  grep -ln -e '"net/http"' -e graphql -e '"os/exec"' "$p"/*.go 2>/dev/null | sed 's/^/platform import: /'
  grep -n -E '(^|[^.A-Za-z])fetch\(' "$p"/*.ts "$p"/*.tsx 2>/dev/null | sed 's/^/fetch call: /'
  grep -n '^type [A-Za-z]* interface' "$p"/*.go 2>/dev/null | grep -v _test | while IFS=: read -r f n rest; do
    name=$(echo "$rest" | sed -n 's/^type \([A-Za-z]*\) interface.*/\1/p')
    m1=$(sed -n "$((n+1)),\$p" "$f" | grep -m1 -o '^	[A-Z][A-Za-z0-9]*(' | tr -d '\t(')
    impl=$( [ -n "$m1" ] && grep -Ho "^func ([a-z]* \*\{0,1\}[A-Za-z0-9]*) $m1(" "$p"/*.go 2>/dev/null | grep -v "_test\.go:" | sed "s/^[^:]*://" | sed 's/^func ([a-z]* \*\{0,1\}\([A-Za-z0-9]*\)).*/\1/' | sort -u | paste -sd, - )
    echo "interface: $f:$n $name  same-package implementers of $m1: ${impl:-none}"
  done
  grep -n '^var _ ' "$p"/*.go 2>/dev/null | sed 's/^/assertion: /'
done

sec "6 EXEMPLAR: $ex (consumer-owned port, adapter in its own package)"
if [ -z "$ex" ]; then echo "no exemplar configured (DESIGN_EXEMPLAR)"; fi
grep -n '^var _ ' "$ex"/*.go 2>/dev/null | grep -v _test | while IFS=: read -r f n rest; do
  echo "assertion   $f:$n:$rest"
  iface=$(echo "$rest" | sed -n 's/^var _ \([A-Za-z0-9_]*\)\.\([A-Za-z0-9_]*\) .*/\2/p')
  pkg=$(echo "$rest" | sed -n 's/^var _ \([A-Za-z0-9_]*\)\..*/\1/p')
  adapter=$(echo "$rest" | sed -n 's/.*= *(\{0,1\}\*\{0,1\}\([A-Za-z0-9_]*\).*/\1/p')
  [ -n "$iface" ] && git grep -n -A6 "^type $iface interface" -- "*/$pkg/*.go" ':!*_test.go' | sed 's/^/consumer    /'
  [ -n "$adapter" ] && grep -n "^type $adapter " "$ex"/*.go | sed 's/^/adapter     /'
  [ -n "$adapter" ] && grep -n "^func New.*) \*\{0,1\}$adapter\b\|^func New$adapter(" "$ex"/*.go | sed 's/^/constructor /'
done

sec "7 CLUSTERS: files in scope over $cap lines (tests included)"
for p in $pkgs; do for f in "$p"/*.go "$p"/*.ts "$p"/*.tsx; do
  [ -f "$f" ] && [ "$(wc -l < "$f" | tr -d ' ')" -gt "$cap" ] && { echo "-- $f"; grep -n -E '^func|^type|^export (default )?(function|const|class)|^(function|const) [A-Za-z]+ *[=(]' "$f"; }
done; done
} > "$out" 2>&1
echo "facts: $out ($(wc -l < "$out" | tr -d ' ') lines). Read it in full: cat -n $out"
