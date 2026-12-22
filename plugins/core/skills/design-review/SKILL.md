---
name: design-review
description: Local design review against the code-design rules — runs a facts script (lint output, sizes, policy sites, interfaces and implementers, the port exemplar, clusters), then an Opus reviewer judges each code-design rule from the facts and returns a verdict, per-rule results and a target design. Diff mode reviews a change; full mode reviews a named area on request. Use for "review the design", "architecture review", "is this well structured", "review <area>", or as implement-work's architecture reviewer. Local only, never in CI or factory jobs. Reads .agents/repo.json.
---

# Design review

The non-deterministic layer. It has no checklist of its own: the criteria are the rules in
`code-design`. Linters already enforce the rules marked **lint** there; this review
covers the **judgement** rules, so the owner reads fewer poor changes. Run it locally only,
never in CI or under `FACTORY_JOB`. Never edit, stash, commit or check out.

## Config

Load config with `repo-config`, required key `design`: `design.exemplar`, `design.go.lint`
(Go design lint command), `design.ts.lint` (optional), `design.arch` (optional structure-test command, e.g. type size), `design.policy` (regex of raw
policy names), `design.cap`. Stop with its error if missing.

## 1. Facts

Mode: `diff` (default: since the merge-base with the default branch, uncommitted
included) or `full <dir>...` (only when the user names an area).

```bash
DESIGN_EXEMPLAR=<design.exemplar> DESIGN_LINT="<design.go.lint>" DESIGN_LINT_TS="<design.ts.lint>" DESIGN_ARCH="<design.arch>" \
DESIGN_POLICY="<design.policy>" DESIGN_CAP=<design.cap> \
sh scripts/design-facts.sh diff .        # or: full . <dir>...
```

## 2. Reviewer (Opus subagent)

Spawn one read-only subagent with `model: opus`. Give it: the full text of `code-design`'s
SKILL.md and of the language files it names for the files in scope (`references/go.md`, `references/typescript.md`), the paths of `smells.md`, `patterns.md` and `principles.md` beside them,
the facts file path, the mode, and the instructions below. It needs nothing
else. Under `implement-work` the architecture reviewer is this subagent.

Instructions for the subagent:
1. Read the `code-design` files you were given in full and name them in your answer. Read the facts file in full with `cat -n` (no head, tail or
   grep). Cite facts as `F<line>`; cite code you read yourself as file:line.
2. For each **lint** rule: report `lint` and the count of its issues in facts §2; do not
   re-judge it. If facts §2 shows no linter for that rule in this repo, report `unverified`.
3. For each **judgement** rule, and the judgement part of a mixed rule: turn the rule's
   "Judge" text into a question, answer it from the facts and the code, and report one of
   `pass`, `finding` (with evidence) or `unverified` (what could not be traced and why).
   Use D3's exact sentence for an interface beside its only implementation. Compare with
   the exemplar (facts §6): name the consumer port, adapter, assertion and constructor by
   file:line.
4. Scope: diff mode judges the code the change touches; issues elsewhere in touched files
   are "adjacent debt". Full mode judges the whole area and ranks structural findings first.
5. Only verified items are findings; suspicions go to UNVERIFIED.

Answer, in this order:
- First line, one of `VERDICT: ACCEPTABLE | ACCEPTABLE-WITH-DEBT | REWORK`.
  diff: REWORK when a judgement rule has a finding on code the change touches, or the
  change adds lint issues; WITH-DEBT when only adjacent debt; ACCEPTABLE otherwise.
  full: REWORK when the area has any finding.
- **RULES**: first the `code-design` files read, then one line per rule: id, lint/pass/finding/unverified, evidence.
- **FINDINGS**, ranked, structural before nits: rule id, severity, F-line or file:line, why.
- **TARGET DESIGN**: packages/files, interface sketch, behaviour-neutral slices. Name the refactorings (`smells.md`) and any pattern (`patterns.md`) used. A smell or principle that breaks no rule is a FOLLOW-UP at most and never changes the verdict.
- **UNVERIFIED**.
- **FOLLOW-UPS**: adjacent debt, one line each (file, rule, task title).

## 3. Hand back

Relay the subagent's answer unchanged, then: under `implement-work`, findings on the slice
go to the implementer and FOLLOW-UPS to `FOLLOWUPS.md`; otherwise offer FOLLOW-UPS as
board tasks and create none without a yes.
