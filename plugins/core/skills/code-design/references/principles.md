# Design principles

Background for judging D1–D4 and for choosing between two designs that both pass them.
Not extra rules: name a principle to explain a finding, never to create one.

## Module shape (Ousterhout, *A Philosophy of Software Design*)

- **Deep modules.** A good module hides much behind a small interface. A wrapper whose
  interface is as complex as its body adds cost and hides nothing.
- **Information hiding.** A decision (format, vendor, protocol, ordering) lives in one
  module. The same knowledge in two places is leakage (D4 is a case of it).
- **Pull complexity down.** The module handles a hard case rather than every caller.
- **Define errors out of existence** where the semantics allow it.
- **Red flags:** pass-through methods, shallow wrappers, two functions that can only be
  understood together, callers that must call in a fixed order, names that are hard to
  choose.

## Function size: a known disagreement

*Clean Code* (Martin) pushes very small functions; Ousterhout argues that over-splitting
gives shallow, entangled helpers ([their exchange](https://github.com/johnousterhout/aposd-vs-clean-code)).
The size linters are a ceiling, not a target. When a limit is hit, extract a step that has
a name and can be read on its own. If the reader must jump between the pieces to
understand either, find a different cut (split by phase, data or actor).

## SOLID, as far as it applies

- **Single responsibility:** one actor per unit (D2).
- **Open/closed:** add a variant by adding code, once a second variant exists, not before.
- **Liskov:** an implementation honours the whole contract of its interface.
- **Interface segregation:** consumers declare the few methods they use.
- **Dependency inversion:** the core owns the interface; the platform depends on it (D3).

## Restraint

- **YAGNI:** no hook, parameter or layer for an imagined need. D3's port for one platform
  is the deliberate exception.
- **Rule of three:** tolerate one duplicate; abstract on the third, when the shape is known.
  Policy is the exception: one place from the start (D4).
- **Composition over inheritance.**

## Go

[Effective Go](https://go.dev/doc/effective_go), [Code Review
Comments](https://go.dev/wiki/CodeReviewComments) and the [Google style
guide](https://google.github.io/styleguide/go/): interfaces belong to the consumer and
stay small; accept interfaces, return concrete types; make the zero value useful; wrap
errors with context and handle each once; no `util` or `common` packages; a package is
named for what it provides.

## React

[Choosing the state structure](https://react.dev/learn/choosing-the-state-structure),
[You might not need an effect](https://react.dev/learn/you-might-not-need-an-effect),
[custom hooks](https://react.dev/learn/reusing-logic-with-custom-hooks): derive during
render instead of storing what can be computed; no contradictory or duplicated state;
effects only synchronise with external systems, user events go in handlers; a custom hook
shares logic, not state.
