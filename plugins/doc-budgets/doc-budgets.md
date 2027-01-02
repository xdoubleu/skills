# doc-budgets

Keeps docs short: per-file line and word budgets, banned and duplicate-numbered files, an added-comment-block limit, no doc pointers in code comments, plus a dead-path check, run on
every edit (Claude Code hook, OpenCode plugin) and in CI.

## Config

Built-in defaults need no config: every `AGENTS.md` and `CLAUDE.md` (any
depth) gets 150 lines and a path check, every `docs/**/*.md` 450 lines, and
no code comment may point at a doc (`commentDocRefs`). To
change them, add `.agents/doc-budgets.json` (or `.claude/doc-budgets.json`, or
`--config FILE`); a key it sets replaces that default, so give the full list:

```json
{
  "budgets": [
    { "glob": "docs/adr/*.md", "maxLines": 60 },
    { "glob": "AGENTS.md", "maxLines": 120 },
    { "glob": "*.md", "maxLines": 200 }
  ],
  "pathCheck": ["AGENTS.md", "docs/*.md"],
  "pathIgnore": ["config/example.yml"]
}
```

- `budgets`: ordered; the first `glob` (shell `case` pattern, `*` crosses `/`)
  matching a repo-relative path sets its `maxLines`. Put specific globs first.
- `pathCheck`: files whose backticked repo paths (a token with a `/`, no
  spaces, wildcards, URLs or `<>{}$`) must exist.
- `pathIgnore`: exact tokens to skip.

Optional keys (all independent; omit what you do not need):

```json
{
  "budgets": [{ "glob": "docs/*.md", "maxLines": 200, "maxWords": 1500 }],
  "commentBlocks": { "maxLines": 6, "globs": ["*.go", "*.sh"] },
  "bannedFiles": [{ "glob": "docs/spec-*.md", "message": "record the decision in an ADR" }],
  "uniqueNumbered": ["docs/adr-*.md"],
  "pathExtensions": ["md", "go", "json"],
  "pathBareNames": false
}
```

- `maxWords` in a budget: word limit beside (or instead of) `maxLines`.
- `commentBlocks`: fail when a diff adds more than `maxLines` consecutive
  `//` or `#` comment lines (not `#!`) to a file matching `globs`. The diff
  is against `BASE_REF` (default `origin/main`) plus untracked files, so
  existing comments never fail; `BASE_REF=HEAD` limits it to uncommitted
  changes. No resolvable base means no check.
- `commentDocRefs`: on by default as `{"exclude": ["*.md", "docs/*"]}`. Fails
  when a comment (`//`, `#`, `/*`, `*`, `--`, `<!--`) in a file not matched by
  `exclude` names a `docs/…/*.md` path or `adr-NNNN`; strings and URLs pass.
  Set `false` to turn it off.
- `bannedFiles`: files matching `glob` must not exist; `message` is printed.
- `uniqueNumbered`: two files matching a glob must not share the first digit
  run in their basename (duplicate ADR numbers).
- Path check accuracy: fenced code blocks are skipped; `{a,b}` groups are
  expanded; git-ignored paths pass (relative to the root or the doc); a path also passes when it is a suffix of
  a repo file (subtree-relative). Only tokens under a top-level repo dir or
  ending in a known extension (`pathExtensions`, default md sh go json yml
  yaml toml js ts tsx sql nix py html css txt) are checked. Bare names
  without `/` are checked only with `pathBareNames: true`.
- Historical opt-out: a line ending in `<!-- historical -->` and lines
  starting `- Affects (historical):` are skipped by the path check.


## Writing standard

Docs and comments state what a reader cannot get from the code: the why,
the constraint, the decision. Cut restatement, changelog prose and
narration. When a file hits its budget, delete or move content rather
than raising the budget.

## Use

- **Claude Code**: `/plugin install doc-budgets@xdoubleu-skills`. The
  `PostToolUse` hook on `Edit|Write|MultiEdit` exits 2 with the violations.
- **OpenCode**: the doc-budgets plugin's OpenCode package —
  `opencode plugin add 'github:xdoubleu/skills#main::path:plugins/doc-budgets'`
  (the edit hook runs these same scripts).
- **CI at a pinned version** (needs `jq`, preinstalled on GitHub runners):

  ```
  git clone --depth 1 --branch doc-budgets-vX.Y.Z https://github.com/xdoubleu/skills /tmp/skills
  /tmp/skills/plugins/doc-budgets/scripts/lint_docs.sh
  /tmp/skills/plugins/doc-budgets/scripts/lint_doc_paths.sh
  ```

  Releases are tags `doc-budgets-vX.Y.Z`. Tags up to `doc-budgets-v1.1.0`
  keep the scripts under `plugins/doc-budgets/scripts/`; tags between then and
  the plugin split use <!-- historical -->
  `plugins/core/scripts/`; new tags use `plugins/doc-budgets/scripts/`.

## Tests

`bash plugins/doc-budgets/tests/run.sh`
