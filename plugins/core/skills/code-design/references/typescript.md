# Code design: TypeScript (web)

Read with [SKILL.md](../SKILL.md), which holds the shared rules D1–D4.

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
Judge: nothing for fetch; whether a lib client hides the vendor is D3's judgement.

## The shared rules in TypeScript

- **D3**: the port is a type in the consuming module; the adapter in `lib/` is typed
  against it.
- **D4**: the decision lives in one `lib/` function used by components; components render,
  they do not decide.
