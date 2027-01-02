---
name: refine-task
description: Refine one factory-board task — grill its scope, then write the spec, type/scope labels and priority into the task. Use when a task is vague, new, or needs its card spec written. Reads .agents/repo.json.
---

# Refine Task

Single-task refinement; wraps `product-analysis:grilling`.

## Config

Load config with `config:repo-config`, required keys: `repoId`, `board.getTask`, `board.updateTask`, `labels.types`, `labels.scopes`, `priorityRule`. Call the board tools by the names under `board.*`; tasks live on the factory board, there is no GitHub-issue mode.

1. `board.getTask`; search `board.listTasks` (no filter on repo if a dependency may live elsewhere) for duplicates and dependencies.
2. Invoke `product-analysis:grilling` on the scope, round by round, until acceptance criteria are concrete. Ask; do not guess.
3. `board.updateTask`: a body in the card's spec format, one type and one scope from the config lists (`labels.fallbackScope` if none fits), and priority by `priorityRule`.
   - **Feature:** **Outcome**, **Evidence** (a docs line, signal or request), **Done when** — each Done when line ends `→ check:` with a test or command; `owner retest (<what>)` only for what no agent can check.
   - **Bug:** **Signal** (with repro), **Root cause**; done when the reported bug is gone. An unknown root cause makes it a spike.
4. If it does not fit one job, slice it (`board.createTask`, Backlog, label `epic:<slug>`) and comment the ids.
5. **Leave the card in Backlog. Only the owner moves cards to Ready; never set Ready.** **Spikes are settled interactively during refinement and never move to Ready**: keep them in Backlog or Needs you, and record the answer as a board comment or ADR.
