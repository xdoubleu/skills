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

These are structural checks. A skill's *behaviour* is not tested: there are no evals.
`evals/triggers.json` holds should/should-not-trigger prompts per skill (the docs gate
requires two of each); `scripts/eval-triggers.sh` runs them against the descriptions
with a model, and `scripts/smoke.sh claude|opencode` installs the marketplace and
checks every skill is listed. Both run from the non-required `evals` CI job (manual
dispatch), not `make check`. Beyond that a skill's quality rests on review.

## Review

PRs auto-merge on a green `ci-pass`, so nobody reads a skill change unless the PR asks.
Rule: a change to a `SKILL.md` body or a hook script is `Verify: review` (the owner
reads the PR); only typo and docs-only changes may auto-merge. Because consumers pin
(below), a bad merge reaches no one until a pin is bumped, which is the second review.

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
  plugin: `doc-budgets-vX.Y.Z` (see its README). Other plugins need no tags.

## Open work

1. Diff `ops-routines` against the repo-local originals (T-747); the originals are
   not in this repo, so it needs a checkout of the consuming repo.
2. In consumers, drop the unused third-party plugins and add the Renovate pin for
   `xdoubleu-skills` (see `inventory.md`).
