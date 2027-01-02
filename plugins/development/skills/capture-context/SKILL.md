---
name: capture-context
description: Write down context the user adds mid-session (a decision, a correction, a constraint, a change of direction, how they want to work) in the same turn, in a shared, versioned place, and answer every comment on work with how a structural check can catch it next time. Use whenever the user gives such context or comments on code, a PR or how you worked, not only when asked to note it.
---

Context left only in the chat is lost when the session compacts or ends. Write it down before moving on.

1. Spot it. A decision ("do X first"), a correction ("no, because..."), a constraint, a changed plan, or a preference about how to work. A plain question or a status request is not.
2. Pick the place, closest first:
   - **A decision**: one line in the decision log, `date · decision · who/why`. The log's path is the optional `decisionLog` key in `.agents/repo.json` (`~` expands). If the key is absent, use the plan or doc the session is already working from and say so; never invent a path or assume the repo has a log.
   - **A change of intent or plan**: the plan the user is working from (a plan file, a plan section, a spec on the board card).
   - **A rule for how to work, in any repo**: a skill or a `docs/` change in the skills marketplace, as its own PR.
   - **An idea that is not part of the work**: the user's ideas inbox. Never straight onto a board as ready work; agents never move cards to Ready anyway (only the owner does).
   - **Repo docs and `AGENTS.md` state intent**: change them only in a docs-only PR, never in the same PR as code.
3. Prefer versioned, shared places over local-only ones. Don't use agent memory or a user-level `CLAUDE.md` unless the user asks.
4. Keep it to the user's words: one line per fact. Don't add your own conclusions as if they were decisions.
5. **A comment on work** (code, a PR, a text, how you worked): fix it, then answer "how can this be made into a structural check?" in the same reply. Do this for every comment, in any session, without being asked.
   - Name the mistake behind the comment, not only this instance, and look for other places that have it.
   - Pick the first level that can catch it: a setting or type that makes it impossible; a rule in a linter the repo already runs; a test; a line in a skill. Prefer existing tools to a new script.
   - Try the check on the mistake before you call it one: it must fail on the old version and pass on the fixed one.
   - Small and proven: open it as its own PR, never in the PR the comment was on. Anything bigger, or a choice the user should make: propose it in one or two lines.
   - If only judgement can catch it, say so and put one line in the skill that covers it. Don't force a check that would flag good work.
6. When a decision changes an open PR, plan or doc it implements, reread that PR or plan against the decision now and update it or name what no longer fits. When you rewrite a plan, read the old version next to the new and name what falls out.
7. Say in one line where it went ("Logged in decision-log.md, plan updated"). If you cannot tell whether something is a decision, ask first.
