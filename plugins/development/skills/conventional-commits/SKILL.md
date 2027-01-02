---
name: conventional-commits
description: Write commit messages and PR titles in Conventional Commits format. Use when committing changes, writing or amending a commit message, or naming a PR.
---

# Conventional Commits

Use `<type>[(<scope>)][!]: <summary>` for every commit message and PR title.

- `type` is one of `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`,
  `build`, `ci`, `chore` or `revert`.
- `scope` is optional: the module, app or area (e.g. `api`, `web`, `infra`).
- The summary is imperative, lowercase and has no trailing period.
- One logical change per commit.
- Mark a breaking change with `!` before the colon and explain it in a
  `BREAKING CHANGE:` footer.
- PR titles use the same form, including `gh pr create --fill`.
