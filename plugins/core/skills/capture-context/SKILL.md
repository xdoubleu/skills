---
name: capture-context
description: Write down context the user adds mid-session (a decision, a correction, a constraint, a change of direction, how they want to work) in the same turn, in a shared, versioned place. Use whenever the user gives such context, not only when asked to note it.
---

Context left only in the chat is lost when the session compacts or ends. Write it down before moving on.

1. Spot it. A decision ("do X first"), a correction ("no, because..."), a constraint, a changed plan, or a preference about how to work. A plain question or a status request is not.
2. Pick the place, closest first:
   - **A decision**: one line in the decision log, `date · decision · who/why`. The log's path is `decisionLog` in `.agents/repo.json` (`~` expands); with no key, use the plan or doc the session is already working from.
   - **A change of intent or plan**: the plan the user is working from (a plan file, a plan section, a spec on the board card).
   - **A rule for how to work, in any repo**: a skill or a `docs/` change in the skills marketplace, as its own PR.
   - **An idea that is not part of the work**: the user's ideas inbox. Never straight onto a board as ready work.
   - **Repo docs and `AGENTS.md` state intent**: change them only in a docs-only PR, never in the same PR as code.
3. Prefer versioned, shared places over local-only ones. Don't use agent memory or a user-level `CLAUDE.md` unless the user asks.
4. Keep it to the user's words: one line per fact. Don't add your own conclusions as if they were decisions.
5. Say in one line where it went ("Logged in decision-log.md, plan updated"). If you cannot tell whether something is a decision, ask first.
