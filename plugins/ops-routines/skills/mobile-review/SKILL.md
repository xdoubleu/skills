---
name: mobile-review
description: Review freshly-written frontend code for mobile usability — measure horizontal overflow, tap-target size and spacing, iOS input zoom and layout shift in a real phone viewport, then read the source for what a browser can't see (hover-only affordances, safe areas, themes) — and report ranked, fix-shaped findings. Use after changing any page or component in the web app, or when asked to "check this on mobile", "review the mobile design", "is this responsive", "does this work on a phone". Reads .claude/repo.config.json.
---

# mobile-review

## Config

Read `.claude/repo.config.json` at the repo root first (schema: this plugin's README). If the file is missing, is not valid JSON, or lacks a required key, stop and say exactly `repo.config.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found`); never guess. A tool key (`board.*`, `ops.tools.*`) is a full MCP tool name or its tail (`get_alerts`, `sentry__search_issues`), matched case-insensitively against the end of a session tool's name; a configured tool missing from the session counts as not configured, so say so and stop. Required here: `ops.web.dir`, `ops.web.viewport`.

Then read the repo's `AGENTS.md`, the `AGENTS.md` of each module in scope, and what they link for this work: the repo's docs, which hold its own tools, paths, thresholds and exceptions. They win on repo facts, this skill on procedure.

This skill runs before `finish-task`. It opens no tasks or PRs: deferred
findings go on the current task or a `refine-task` follow-up.

## Scope

Only `ops.web.dir`: what the user named, or else
`git diff --stat <defaultBranch>...HEAD -- <ops.web.dir>` plus unstaged
changes. Read the changed components in full, including the layout that
contains them: mobile failures are usually a parent's constraints meeting a
child's intrinsic width.

The reference viewport is `ops.web.viewport`: one thumb, no hover, no
keyboard. Add a 320px pass only for tables and wide numeric readouts.

## Measure first

If `ops.web.auditCommand` is set, run it with the changed routes. The repo's docs
say how it signs in, what data it sees, and which flags it takes. Otherwise
open the routes yourself in a headless browser at the viewport, in both
themes, and measure:

- **horizontal overflow:** the outermost elements wider than the viewport;
- **small tap targets:** interactive elements under 44 × 44px, unless they
  sit inside a tappable ancestor of at least 44px;
- **crowded tap targets:** targets less than 8px apart;
- **iOS focus zoom:** fields with a font size under 16px;
- **layout shift:** CLS over 0.1, naming the worst-shifting elements;
- **failed requests:** an error state was what got measured.

Shifts after a mutation aren't covered: add or move an item by hand with a
`PerformanceObserver({type: 'layout-shift'})` running, and check that only
the changed item moved. If a page renders only a loading or error state
without live data, render the component on a temporary route with mock props,
audit it, then delete the route. If the app can't start, do the static checks
alone and mark the findings unmeasured.

## Static checks

Greps are leads: confirm each by reading the component and its container.
The class names assume Tailwind; the repo's docs map them to the repo's primitives.

- **Layout:**
  - fixed widths and heights in px (`w-[`, `min-w-[`, `max-w-[`, `h-[`);
  - `flex` rows of 3 or more items without `flex-wrap`;
  - `grid-cols-N` (N ≥ 2) without a breakpoint prefix;
  - a `<table>` without a scroll container or a card-per-row fallback;
  - long unbroken strings without `break-words`/`truncate` and `min-w-0`
    on the flex parent;
  - `100vh`/`h-screen` instead of `100dvh`.
- **Touch:**
  - a primitive or call site that shrank a target (`size="sm"`, `h-6`);
  - icon-only buttons and close `×` buttons;
  - `hover:` with no non-hover equivalent;
  - native `title` tooltips, which never show on touch.
- **Forms:**
  - `text-sm`/`text-xs` on inputs, which triggers iOS zoom;
  - numeric, email and search fields without `inputMode`/`type`;
  - submit buttons and `fixed bottom-0` bars hidden by the on-screen
    keyboard;
  - dialogs taller than the viewport that don't scroll internally.
- **Stable layout:**
  - data lists need a deterministic order (a sort key, or a tiebreaker in
    `ORDER BY`) and a stable `key`, never the index;
  - an optimistic update must sort like the server, or the refetch
    reorders the list;
  - a mutation must not swap the whole list for a spinner: patch the cache;
  - loading text in place of a sized region needs a skeleton of the final
    size;
  - late content above existing content needs reserved space.
- **Visual:**
  - check both themes;
  - fixed top and bottom elements need `env(safe-area-inset-*)`;
  - a sticky header taller than 15% of the viewport is too tall;
  - a slow tap needs visible feedback.

## Steps

1. Establish the scope, measure, and read the changed components.
2. Run the static checks. For a large diff, delegate the grep sweep to a
   subagent that returns only `file:line` hits.
3. Screenshot at the viewport in both themes when a finding's cause isn't
   obvious from the source.
4. Report the findings ranked **Broken** (sideways scroll, untappable,
   hover-only), **Degraded** (cramped, truncated, zooming) and **Polish**.
   Each finding has a `file:line`, the measured failure, and the exact class
   or primitive change. There is no finding without a fix.
5. Close the enforcement gap. A class-string or element pattern gets a lint
   rule in the same change, in the rules directory the repo's docs name. A problem
   only measurement can catch gets a check in the audit script. Only design
   judgement stays review-only.
6. Apply the fixes when asked, or when they are small and local; otherwise
   report them. Then `finish-task`.
