# Code design: Go

Read with [SKILL.md](../SKILL.md), which holds the shared rules D1–D4.

**G1 File size** — lint (revive `file-length-limit`, 400 lines, tests included).
Choice: split before a file passes 400 lines, by D2's clusters. Reason: past that size a
file nearly always holds several clusters. Judge: nothing; the linter decides.

**G2 Function size and complexity** — lint (funlen 100/50, cyclop 30, gocognit 20,
maintidx 20). Choice: extract steps into named funcs. Judge: nothing.

**G3 Type size** — lint (archtest `TestNoGodTypes`: more than 20 fields, 40 methods or
methods spread over 8 files fails; `models/` plain data skipped). Choice: when a group of
fields is used only by a group of methods, extract them as a collaborator type; the old
type becomes wiring. Reason: a god type has every reason to change. Judge: nothing for the
caps; whether the split follows actors is D2.

**G4 Interface size** — lint (interfacebloat, 10 methods). Choice: small role interfaces
per consumer; compose where needed. Judge: nothing.

**G5 Platform imports only in adapters** — lint once adapters exist (depguard: deny
`net/http` and vendor SDKs in core packages, allow in `*/forge/**`, `githubapp/**`).
Judge: nothing when enabled; before that, D3 covers it.

## The shared rules in Go

- **D3**: the adapter asserts the port at compile time (`var _ core.CodeHost =
  (*Client)(nil)`) and has a constructor (`NewX`). An interface inside the adapter package
  over the raw client is fine. Cite the exemplar's consumer port, adapter, assertion and
  constructor.
- **D4**: forbidigo (lint) limits the raw setting and the vendor fields derived from it to
  the policy package and the listed transport, storage and test fixture files.
