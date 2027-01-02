---
name: skill-evals
description: Test whether a skill works, which model and effort it needs, and whether it or one of its instructions is still needed. Use when adding or substantially changing a skill, when a new model comes out, when asked to "write evals for this skill", "eval the skills", "which model does this skill need", "is this skill still useful", or when reading skill eval results.
---

# Skill evals

Two kinds: **trigger** evals ask whether the description selects the skill; **behaviour**
evals run a realistic task and check what the agent left behind.

## Tools

In the `xdoubleu/skills` repo, run from its root:

| Question | Command |
|---|---|
| Does the description trigger? | `scripts/eval-triggers.sh` |
| Cheapest model and effort that passes? | `scripts/eval-ladder.sh [case ...]` |
| Does the skill add anything on this model? | `scripts/eval-behaviour.sh --model <m> --effort <e> --case <case>` |
| Is this instruction still needed? | the same, with `SKILL_FILE=<trimmed SKILL.md>` in front |

In another repo, use `claude plugin eval` (`--help` lists its options) and apply the same
method. All of these need the `claude` CLI and spend the user's usage: start with one case
and one run, and say what a full run will cost before a large one.

## 1. Write a case

1. Pick one behaviour the skill exists for, or one mistake it prevents. Add the opposite
   case too: a question that must not be logged, a branch that must be kept.
2. Build the smallest repo that shows it. Copy the nearest case in a plugin's `evals/` folder (search `plugins/*/evals/`).
3. Prompt as a user would. Don't name the skill or hint at the answer.
4. Grade outcomes with deterministic checks: files, refs, a gate's log, the exact message
   the skill promises. Grade wording only where the wording is the contract; use an LLM
   judge last. Whether the skill was invoked is an indicator, not a pass condition.
5. Fake what is outside the sandbox (`gh`, MCP servers). Never let a case reach a real
   board, tracker or production. A skill that cannot be faked yet gets no case; say so.

## 2. Check the case before the skill

Run it once on the cheapest model with `--keep-temp` and read the trace, for passes as well
as failures. Discard a run, and fix the case, when:

- the sandbox or permission mode blocked the agent (`harness-ok` failed)
- the agent passed without doing what the case is about
- a hook or the user's own config did the work, or influenced it
- the run ended on a usage limit or another error: that is no result, not a failure

If the skill bundles a script, also run it directly on the case's repo: an agent can hide a
script's bug by working around it.

## 3. Climb from the cheapest model

Start on the cheapest model at low effort and retry only the failures one step up: more
effort first, then a bigger model. Use three runs per case, more when a result is split.

A case that needs a high step is first a reason to improve the skill. If the skill was not
invoked, fix its description. If it was invoked and not followed, make that step clearer.

## 4. Decide what to keep

On a new model, or when a skill looks redundant, compare with and without it on the model
that will really run it:

- **Same score:** check first that the case can fail, for example on an older or smaller
  model. If it can, the skill or instruction is a candidate for removal.
- **Lower with the skill:** it gets in the way; trim it.
- **Keep regardless:** facts a model cannot know (paths, config keys, exact messages), the
  user's preferences, and safety rules. A passing baseline does not make these redundant.

Trim one instruction at a time. Propose removals; the user decides.

## 5. Report

Per case: cheapest passing step, runs passed, and with/without scores if compared. Name
discarded runs, split results and skills without a case. Put changed expectations in the PR
with the reason; never change one only to make a run pass.
