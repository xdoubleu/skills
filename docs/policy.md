# Quality and versioning policy

## What gates a change

`make check` (CI runs `lint`, `test`, `docs`; `ci-pass` is the required check):

- **lint**: JSON parses; shell scripts are executable and shellcheck-clean.
- **test**: scripts parse; `marketplace.json` lists exactly `plugins/*` with matching
  names; no plugin sets `version`; every script a hook runs exists; each plugin's own
  `tests/run.sh` passes.
- **docs**: every `SKILL.md` has frontmatter with `name` equal to its directory and a
  `description` of at most 1024 characters that says when to use the skill; skill names
  are unique (the skills CLI flattens plugins); `SKILL.md` is at most 500 lines; every
  plugin is listed in the README.

These are structural checks. Model-backed evals are run by hand, not by `make check`:

- **Triggers**: `evals/triggers.json` holds should/should-not-trigger prompts per skill
  (the docs gate requires two of each); `scripts/eval-triggers.sh` runs them against the
  descriptions.
- **Behaviour**: each plugin's `evals/<case>/` holds end-to-end cases: `setup.sh` builds a
  repo (helpers in `evals/bin/eval-lib.sh`), `case.yaml` checks what the agent left behind.
  `scripts/eval-ladder.sh [case ...]` finds the cheapest model that passes each;
  `scripts/eval-behaviour.sh` runs one model with and without one plugin (`PLUGIN=<name>` or
  `--case`). Skills that need a board, an error tracker, production or real CI have no case yet.
- **Install**: `scripts/smoke.sh claude|opencode` installs the marketplace and checks
  every skill is listed.

Triggers and install also run from the non-required `evals` CI job (manual dispatch).
Beyond that a skill's quality rests on review.

**Cheapest first.** Both scripts climb `evals/ladder.txt`: everything runs on the cheapest
model at low effort, and only failures are retried one step up. A skill that needs a high
step is a hint to make it clearer before paying for a bigger model.

**On a new model**, update the ladder and rerun. Then run `eval-behaviour.sh --model <new>`:
if the no-plugin arm matches the plugin arm, the skill may no longer be needed. To test one
instruction, run with `SKILL_FILE=<trimmed copy>` and compare.

**Reading results.** `used-skill`, `ran-script` and `harness-ok` are indicators, not part of
the score. A failed `harness-ok` means the sandbox got in the way: discard that run. Read
the trace (`--keep-temp`) before trusting a surprising score, good or bad.

## Review

Review by default: nothing auto-merges (`.agents/repo.json` `autoMerge` is absent or
`never`), and skills never arm auto-merge unless a repo explicitly allows it. The owner
reads PRs; a change to a `SKILL.md` body or a hook script is `Verify: review`. Because
consumers pin (below), a bad merge reaches no one until a pin is bumped, which is the
second review. A new plugin also needs its name added to the consumer's enabled
plugins before its skills appear there.

## Versioning

- **No `version` in `plugin.json`** (the gate enforces it). Claude Code caches a plugin
  by version; with none, the commit SHA is the version and every new commit is an update.
- **Consumers pin the marketplace to a commit**, the same as the third-party
  marketplaces. Device configs that float `xdoubleu-skills` should pin too: a floating
  `main` means one bad merge reaches every harness and every unattended job at once.
- **Bumping the pin**: Renovate with a `customManagers` regex manager over the
  consumer's marketplace config and the `git-refs` datasource for
  `https://github.com/xdoubleu/skills`. The PR is the review point.
- **Release tags** only where a consumer runs the scripts from CI rather than as a
  plugin: `doc-budgets-vX.Y.Z` (see `plugins/doc-budgets/doc-budgets.md`). Nothing else needs tags.

## Open work

1. In consumers, drop the unused third-party plugins and add the Renovate pin for
   `xdoubleu-skills` (see `inventory.md`).
