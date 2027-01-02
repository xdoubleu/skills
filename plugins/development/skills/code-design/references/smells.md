# Code smells and the refactoring that answers each

After Fowler, *Refactoring* (2nd ed.); move names match the
[online catalog](https://refactoring.com/catalog/). A smell is a reason to look, not a
verdict. Use these names in findings and target designs.

| Smell | Sign | Usual moves | Rule |
|---|---|---|---|
| Large Class | many fields used by separate method groups | Extract Class | G3, D2 |
| Long Function | needs comments to mark its phases | Extract Function, Split Phase, Replace Temp with Query | G2, T1 |
| Long Parameter List | many or flag arguments | Introduce Parameter Object, Preserve Whole Object, Remove Flag Argument | T1 |
| Divergent Change | one file changes for unrelated reasons | Split Phase, Move Function, Extract Class | D2 |
| Shotgun Surgery | one change touches many places | Move Function, Move Field, Combine Functions into Class | D4 |
| Feature Envy | a function mostly uses another module's data | Move Function | D1 |
| Insider Trading | two modules reach into each other | Move Function, Hide Delegate | D1 |
| Repeated Switches | the same branch on a kind or flag in several places | Replace Conditional with Polymorphism, or one decision function | D4 |
| Primitive Obsession | strings and bools standing for domain concepts | Replace Primitive with Object, Replace Type Code with Subclasses | D4, D3 |
| Data Clumps | the same values travel together | Introduce Parameter Object, Extract Class | D1 |
| Duplicated Code | same logic twice | Extract Function, Slide Statements, Pull Up Method | D4 if policy |
| Global Data, Mutable Data | state anyone can change | Encapsulate Variable, Change Reference to Value | D1 |
| Temporary Field | field set only in some flows | Extract Class, Introduce Special Case | G3 |
| Data Class | data whose behaviour lives elsewhere | Move Function | D1 |
| Message Chains | `a.B().C().D()` | Hide Delegate | |
| Middle Man | mostly forwards calls | Remove Middle Man, Inline Function | |
| Lazy Element | a unit that does too little to earn its name | Inline Function, Inline Class | |
| Speculative Generality | hooks and layers nothing uses | Collapse Hierarchy, Inline, Remove Dead Code | |
| Alternative Classes with Different Interfaces | same job, different shapes | Change Function Declaration, extract a shared interface | D3 |
| Refused Bequest | an implementation stubs methods out | Split the interface | G4 |
| Loops | index bookkeeping hides intent | Replace Loop with Pipeline, where the language reads better so | |
| Mysterious Name | the name does not say what it does | Rename | |
| Comments | a comment explains confusing code | Extract Function, Rename, Introduce Assertion | |

## Moving safely

Small behaviour-neutral steps with tests green between them. For a change too big for one
PR use **Branch by Abstraction** (put an interface in front, move callers, swap the
implementation) or **Strangler Fig** (grow the new path beside the old, then delete the
old). For untested code, first add characterisation tests at a seam (Feathers, *Working
Effectively with Legacy Code*). **Parallel Change** (expand, migrate, contract) changes a
signature or schema without a flag day.
