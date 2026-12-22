---
name: code-design
description: The design criteria for Go and TypeScript code — where code goes, ports and adapters, one policy in one place, size limits for files, functions, types and components, and splitting by responsibility. Each rule gives the choice, the reason, how to judge it, and whether a linter enforces it. Use when writing or changing code that adds to a large file, type or component, calls an external platform (GitHub, HTTP, exec, fetch), reads a setting that decides behaviour, or when planning a refactor. design-review judges code against these rules.
---

# Code design

The single source of design criteria. Implementers follow it; `design-review` turns every
rule below into a question. Rules marked **lint** are enforced by the repo's linters in
`make lint` and CI: obey them, never re-judge them in a review. Rules marked
**judgement** have no deterministic check: a reviewer decides them from evidence.
A **lint** rule is only enforced once the repo has enabled its linter; new code follows it either way.
Tests are code: every rule applies to test files too unless a rule says otherwise.

## Go

**G1 Where code goes** — judgement.
Choice: before writing, state "this goes in <package>/<file> because <who asks for it to
change>". Reason: code placed by convenience (the nearest big type) collects unrelated
reasons to change. Judge: for each new func/field, name its actor; if it joins a type or
file that serves a different actor, it is misplaced.

**G2 One reason to change per file** — judgement.
Choice: a file has a one-sentence purpose without "and"; split by actor (forge, board,
sandbox, session log, security, transport). Reason: mixed files force unrelated reviews
and conflicts. Judge: group the file's funcs and types into clusters (facts §7) and name
the actor of each; more than one actor is a finding.

**G3 File size** — lint (revive `file-length-limit`, 400 lines, tests included).
Choice: split before a file passes 400 lines, by G2's clusters. Reason: past that size a
file nearly always holds several clusters. Judge: nothing; the linter decides.

**G4 Function size and complexity** — lint (funlen 100/50, cyclop 30, gocognit 20,
maintidx 20). Choice: extract steps into named funcs. Judge: nothing.

**G5 Type size** — lint (archtest `TestNoGodTypes`: more than 20 fields, 40 methods or
methods spread over 8 files fails; `models/` plain data skipped). Choice: when a group of
fields is used only by a group of methods, extract them as a collaborator type; the old
type becomes wiring. Reason: a god type has every reason to change. Judge: nothing for the
caps; whether the split follows actors is G2.

**G6 Interface size** — lint (interfacebloat, 10 methods). Choice: small role interfaces
per consumer; compose where needed. Judge: nothing.

**G7 Behind a port** — judgement (boundary part: lint, see G8).
Choice: every external platform sits behind a port. The **consumer** declares the
interface in its own package, named for the **role** (`CodeHost`, `PullRequestSource`),
with domain types only. The **adapter** lives in its own package, imports the core, maps
intent to vendor calls, asserts the port at compile time (`var _ core.CodeHost =
(*Client)(nil)`), and has a constructor (`NewX`). An interface inside the adapter package
over the raw client is fine. Do this even with one platform: core tests need no HTTP fakes,
vendor quirks stay in one package, a vendor change touches one place.
Judge: for each interface in facts §5, read where it is declared and implemented. When a
vendor- or platform-named interface sits beside its only implementation in one package,
or core code builds vendor concepts (auto-merge flags, reviewer logins, GraphQL ids),
write exactly: "<Iface> is not behind a port: <Impl> implements it in the same package
(<file:line>)". Compare with the exemplar in facts §6 (consumer port, adapter, assertion,
constructor) and cite it.

**G8 Platform imports only in adapters** — lint once adapters exist (depguard: deny
`net/http` and vendor SDKs in core packages, allow in `*/forge/**`, `githubapp/**`).
Judge: nothing when enabled; before that, G7 covers it.

**G9 One policy, one mechanism** — lint for the names (forbidigo: the raw setting and the
vendor fields derived from it may only appear in the policy package and in the listed
transport/storage files and test fixtures), judgement for the decision.
Choice: a setting that decides behaviour is read in exactly one small, dependency-free
package that returns a decision value (`reviewpolicy.For(requireReview, owner)`).
Callers pass the decision on; they never branch on the raw flag or rebuild vendor fields.
Mapping it between layers (proto ↔ model ↔ storage) is fine. A shared predicate with
different reactions per caller (e.g. `PushUnavailable(err)`) is one mechanism.
Judge: classify each facts §4 site as OUTCOME (branches on it, returns it as a decision,
derives a value), MAPPING, STORAGE/TRANSPORT or TEST. More than one OUTCOME site in any
module is a finding; list each by file:line.

## TypeScript (web)

**T1 File and function size** — lint (`max-lines` 400, `max-lines-per-function` 100,
`complexity` 20, `max-depth` 4, `max-params` 4, `max-classes-per-file` 1; tests included).
Choice: split a component into sub-components and hooks; split a suite into `describe`
blocks per behaviour, each under 100 lines. Judge: nothing.

**T2 God component or hook** — lint for the count (`design/max-state-hooks`: more than 8
useState/useReducer in one function), judgement for the split. Choice: one custom hook per
concern (form state, server state, UI toggles); server state in a query hook. Judge: name
the concerns in the component; more than one owner of state is a finding.

**T3 One API boundary** — lint (`no-restricted-globals` fetch outside `lib/`) plus the
existing dependency-cruiser domain rules (`npm run arch:check`). Choice: components and
hooks call typed clients in `lib/` (e.g. `lib/client.ts`), never `fetch` or an SDK.
Judge: nothing for fetch; whether a lib client hides the vendor is G7's judgement.

**T4 One decision in one place** — judgement. Choice: a rule that decides behaviour lives
in one `lib/` function used by components; components render, they do not decide. Judge:
grep the setting (facts §4); more than one OUTCOME site is a finding.

## Refactoring

- A refactor PR is behaviour-neutral: move first, change later; it never mixes with a
  feature or a fix. Moving a cluster to its own file in the same package is its own commit.
- New rules land one per PR, together with the fixes that rule needs, so CI stays green.
  A rule too big for one PR is scoped to the packages already fixed and widened PR by PR
  (an explicit, reviewed scope list; never a per-file count baseline).
- Docs or skills and code never share a PR.

## Debt you see but do not fix

Report it in the outcome or PR: file:line, the rule (G1–T4), a target, a task title.
Under `implement-work` it goes to `FOLLOWUPS.md`; elsewhere offer it as a board task and
create none without a yes.
