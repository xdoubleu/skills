---
name: code-design
description: The design criteria for Go and TypeScript code — where code goes, ports and adapters, one policy in one place, size limits for files, functions, types and components, and splitting by responsibility. Each rule gives the choice, the reason, how to judge it, and whether a linter enforces it. Use when writing or changing code that adds to a large file, type or component, calls an external platform (GitHub, HTTP, exec, fetch), reads a setting that decides behaviour, or when planning a refactor. Also use to review a change or an area for design: "is this well structured", "architecture review", "review the design of <area>".
---

# Code design

The single source of design criteria, for writing code and for reviewing it.

## Which files to read

This file holds the rules for every language. **Also read, before writing or judging code:**

| Files touched or planned | Read |
|---|---|
| `.go` | [references/go.md](references/go.md) |
| `.ts`, `.tsx` | [references/typescript.md](references/typescript.md) |

A change that touches both reads both.

**Knowledge base** (industry practice; vocabulary and options, never extra rules):

| When | Read |
|---|---|
| Naming what is wrong, or planning a refactor | [references/smells.md](references/smells.md) |
| Proposing or choosing a design | [references/patterns.md](references/patterns.md) |
| Two designs both pass the rules, or a size limit forces a split | [references/principles.md](references/principles.md) |

## Reading a rule

Rules marked **lint** are enforced by the repo's linters in `make lint` and CI: obey them,
never re-judge them in a review. Rules marked **judgement** have no deterministic check: a
reviewer decides them from evidence. A **lint** rule is only enforced once the repo has
enabled its linter; new code follows it either way. Tests are code: every rule applies to
test files too unless a rule says otherwise.

## Shared rules

**D1 Where code goes** — judgement.
Choice: before writing, state "this goes in <package>/<file> because <who asks for it to
change>". Reason: code placed by convenience (the nearest big type) collects unrelated
reasons to change. Judge: for each new func/field, name its actor; if it joins a type or
file that serves a different actor, it is misplaced.

**D2 One reason to change per file** — judgement.
Choice: a file has a one-sentence purpose without "and"; split by actor (forge, board,
sandbox, session log, security, transport). Reason: mixed files force unrelated reviews
and conflicts. Judge: group the file's funcs and types into clusters and name
the actor of each; more than one actor is a finding.

**D3 Behind a port** — judgement (boundary part: lint, see the language file).
Choice: every external platform sits behind a port. The **consumer** declares the
interface in its own package or module, named for the **role** (`CodeHost`,
`PullRequestSource`), with domain types only. The **adapter** lives apart, depends on the
core, maps intent to vendor calls and is checked against the port by the compiler. Do this
even with one platform: core tests need no HTTP fakes, vendor quirks stay in one place, a
vendor change touches one place.
Judge: for each interface the code touches, read where it is declared and implemented. When a
vendor- or platform-named interface sits beside its only implementation in one package,
or core code builds vendor concepts (auto-merge flags, reviewer logins, GraphQL ids),
write exactly: "<Iface> is not behind a port: <Impl> implements it in the same package
(<file:line>)". Compare with a port and adapter the repo already has, and cite it.

**D4 One policy, one mechanism** — judgement for the decision (names: lint, see the
language file).
Choice: a setting that decides behaviour is read in exactly one small, dependency-free
place that returns a decision value (`reviewpolicy.For(requireReview, owner)`). Callers
pass the decision on; they never branch on the raw flag or rebuild vendor fields. Mapping
it between layers (wire ↔ domain ↔ storage) is fine. A shared predicate with different
reactions per caller (e.g. `PushUnavailable(err)`) is one mechanism.
Judge: search for the setting and the values derived from it; classify each site as OUTCOME (branches on it, returns it as a decision,
derives a value), MAPPING, STORAGE/TRANSPORT or TEST. More than one OUTCOME site in any
module is a finding; list each by file:line.

**D5 Group by subject (vertical slices)** — judgement.
Choice: a package or folder holds one subject (`routines`, `pullrequests`, `chats`) with
its own handlers, logic, storage and types; it is not a layer (`services`,
`repositories`, `models`, `hooks`) collecting every subject. Layers may exist inside a
slice. Slices reach each other through a narrow interface of the consumer (D3), and
shared code stays small and domain-free. Reason: a change to one subject stays in one
place, and a layer package grows with every feature, as does the one type holding its
dependencies.
Judge: name the subjects in each touched package or folder; more than one is a finding,
and so is one type serving several. New code for a subject goes in its slice, created if
missing, even where the repo is still layered. Moving old code is a follow-up.

**D6 Tests pin the clock** — judgement.
Choice: a test that compares a day, time or timezone fixes the clock and timezone it
expects instead of reading the real ones. Reason: a test reading the wall clock fails on
a different day, near midnight or on another machine. Judge: look for date or time
comparisons in tests that build "now" themselves or depend on the machine's timezone.

## Reviewing

At the end of a piece of work, and on request, a read-only reviewer (`model: opus`) checks
the design against this skill. It did not write the code.

- **Scope:** the change since the merge-base with the default branch, uncommitted files
  included; or the area the user names, or the whole codebase when asked.
- Read the language files for what is in scope. Read the changed code and what it calls,
  not only the diff.
- Lint rules belong to CI: report one only where the repo has no linter for it.
- **Judge the ground the change builds on**, not only its lines: ask whether the types,
  files and packages it touches would still hold after many more changes like this one.
  For every touched type, count its fields, methods and files across the package and give
  the type-size result, passing or not. A structure that will not scale is a follow-up
  (rule id, file:line, target, task title) in every verdict, even when this change is
  right to leave it alone.
- Answer with `VERDICT: ACCEPTABLE | ACCEPTABLE-WITH-DEBT | REWORK` first (REWORK: a rule
  broken by the code in scope; WITH-DEBT: only in code around it), then findings ranked,
  structural first, each with rule id and file:line; then a target design in
  behaviour-neutral steps; then what could not be verified.

## Refactoring

- A refactor PR is behaviour-neutral: move first, change later; it never mixes with a
  feature or a fix. Moving a cluster to its own file in the same package is its own commit.
- New rules land one per PR, together with the fixes that rule needs, so CI stays green.
  A rule too big for one PR is scoped to the packages already fixed and widened PR by PR
  (an explicit, reviewed scope list; never a per-file count baseline).
- Docs or skills and code never share a PR.

## Debt you see but do not fix

Report it in the outcome or PR: file:line, the rule id, a target, a task title.
Under `implement-work` it goes to `FOLLOWUPS.md`; elsewhere offer it as a board task and
create none without a yes.
