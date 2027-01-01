# Code design: Go

Read with [SKILL.md](../SKILL.md), which holds the shared rules D1–D6.

**G1 File size** — lint (revive `file-length-limit`, 400 lines, tests included).
Choice: split before a file passes 400 lines, by D2's clusters. Reason: past that size a
file nearly always holds several clusters. Judge: nothing; the linter decides.

**G2 Function size and complexity** — lint (funlen 100/50, cyclop 30, gocognit 20,
maintidx 20). Choice: extract steps into named funcs. Judge: nothing.

**G3 Type size** — lint (archtest `TestNoGodTypes`: more than 20 fields, 40 methods or
methods spread over 8 files fails; plain data types skipped). Choice: when a group of
fields is used only by a group of methods, extract them as a collaborator type; the old
type becomes wiring. Reason: a god type has every reason to change. Judge: nothing for the
caps; whether the split follows actors is D2.

**G4 Interface size** — lint (interfacebloat, 10 methods). Choice: small role interfaces
per consumer; compose where needed. Judge: nothing.

**G5 Platform imports only in adapters** — lint once adapters exist (depguard: deny
`net/http` and vendor SDKs in core packages, allow in adapter packages only).
Judge: nothing when enabled; before that, D3 covers it.

**G6 One struct (and its methods) per file** — judgement (lint once the repo enables a
rule). Choice: a file holds one struct and its methods; interfaces may sit beside the code
that uses them. Reason: one type per file keeps its shape and size easy to see and splits
unrelated changes. Judge: a file with a second struct (other than an interface) is a
finding; group interfaces used by the code in that file there.

**G7 SQL only in `.sql` files and generated sqlc** — judgement (lint once the repo
enables an SQL-in-Go rule). Choice: no SQL in Go outside generated sqlc files; migrations
and queries live in `.sql` files. The only exception is an explicit `// sql: dynamic`
comment marking a query that cannot be static. Reason: SQL in Go strings bypasses the
query tools and linting. Judge: search Go files for SQL; any query outside generated
sqlc files or an explicit `// sql: dynamic` exception is a finding.

## The shared rules in Go

- **D3**: the adapter asserts the port at compile time (`var _ core.CodeHost =
  (*Client)(nil)`) and has a constructor (`NewX`). An interface inside the adapter package
  over the raw client is fine. Cite the exemplar's consumer port, adapter, assertion and
  constructor.
- **D4**: forbidigo (lint) limits the raw setting and the vendor fields derived from it to
  the policy package and the listed transport, storage and test fixture files.
