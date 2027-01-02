# Patterns: pick by problem

From Gamma et al., *Design Patterns* (GoF) and Fowler, *Patterns of Enterprise Application
Architecture* ([catalog](https://martinfowler.com/eaaCatalog/)). Start from the problem and
use the lightest form the language gives: many GoF patterns are a function, an interface or
a module in Go and TypeScript. Introducing a pattern with one variant and no platform
boundary is Speculative Generality.

## Boundaries and layers

| Problem | Pattern | Form here |
|---|---|---|
| Core needs an external system | Gateway / Adapter (ports and adapters) | role interface in the consumer, adapter apart (D3) |
| A vendor's model leaks into the domain | Anti-corruption layer (Evans) | map to domain types inside the adapter |
| Persistence mixed with rules | Repository, Data Mapper | storage behind a domain-shaped interface |
| Handlers hold business logic | Service Layer | handlers translate; services decide |
| Wire and domain types coupled | Data Transfer Object | generated or plain types mapped at the edge |
| Complex subsystem, simple need | Facade | one small package function or type |

## Behaviour

| Problem | Pattern | Form here |
|---|---|---|
| Interchangeable algorithm | Strategy | a function value; an interface if it has several methods |
| Behaviour depends on a lifecycle state | State | a transition table or function; types per state only if each has real behaviour |
| Add logging, retry, auth around a call | Decorator / middleware | wrap the same interface or `http.RoundTripper` |
| A rule that decides what happens | Policy / Specification | pure function returning a decision value (D4) |
| "Nothing there" checked everywhere | Special Case (Null Object) | a value that behaves correctly when empty |
| Queued, retried or audited actions | Command | a data struct plus one executor |
| Others react to an event | Observer | a callback or channel; events only across real boundaries |
| Same steps, one varies | Template Method | a function taking the varying step |

## Construction

| Problem | Pattern | Form here |
|---|---|---|
| Choose an implementation | Factory | a `NewX` function; wiring in one composition root |
| Many optional settings | Builder | functional options (Go), an options object (TS) |
| One shared instance | Singleton | avoid: create once at the root and pass it in |

## React

Container and presentational split (data in a hook, rendering in the component); compound
components for a family sharing state; reducer for state whose transitions have rules.
