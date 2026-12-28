# PROJECT.md — Trade Control Protocol (TCP)

Read this first. Then read AGENTS.md, docs/design.md, docs/ledger.md, and
docs/decisions.md, in that order, before writing a single line of code.

## What this is

TCP is a slow, presence-required incremental logistics game: draw routes
between systems, buy the ships that fly them, and watch a graph of your own
making congest and compound. No clicking, no offline progress — the galaxy
only moves while the game runs. Systems are the graph nodes; each produces
and demands resources directly. Routes are free multi-stop single-resource
lines; ships are bought per route. The tone is deadpan corporate cosmic
horror, and system names come from computer-science researchers (papers,
proofs, algorithms — never founders, CEOs, or capital).

## The law

- GIT IS OFF LIMITS unless the owner explicitly authorizes git in the session:
  no add, commit, push, pull, fetch, branch, checkout, stash, rebase, merge,
  tag, restore, or any other git command. All git is the human's. Agent output
  is uncommitted working-tree changes that the human reviews, commits, pushes.
- Never touch .godot/ or builds/ or anything outside the repo.
- No new addons, plugins, or binary assets (fonts, images) without approval.
  The repo stays text.
- No balance numbers in code: all content lives in data/*.json. The loader
  fails loudly.
- Economy state is never float: money and quantities use src/sim/bignum.gd.
- Player-facing text obeys the AGENTS.md voice: deadpan corporate; systems named
  for CS researchers.
- UI renders in the default engine theme until the art pass. Art backlog: docs/art_backlog.md.
- Color is information: resources are shapes in tables/slots, but each route
  carries its resource's color on the map and on its tags — one hue per
  resource, from data/resources.json. This is the one exemption to the
  default-theme greybox law.
- UI components are .tscn scene files (text only); src/main/main.tscn remains
  the root scene. Component scenes: src/ui/components/generate_components.gd.
- The top bar shows owned things only.

## Where things are

| Path | What it is |
|---|---|
| src/sim/ | headless economy: pure RefCounted logic, no rendering |
| src/render/ | map, ships, fog, CRT overlay (reads sim, never mutates) |
| src/ui/ | UI panels + scene components in components/ (reads sim, never mutates) |
| src/main/ | the root scene, wires sim to views |
| data/ | all content: systems, resources, ships, names, flavor |
| tests/ | headless test runner (tests/run_tests.gd) |
| docs/ | design (design.md), concept map (ledger.md), decision log (decisions.md) |
| AGENTS.md | architecture and style law |

## Current state

v0.1.0 — core reset (decisions #040), Mini Metro with cargo: four systems
(Euler, Dijkstra, Turing, Shannon) producing and demanding ore, food, and fuel
directly, depot cap 200 per resource, demand draining stock unpaid. Free
player-drawn routes of 2–6 stops, one resource per line, rendered as polylines
in their resource colors. Ships bought per route (150 CR shuttle, 10 capacity,
12 px/s) shuttle the stops with distance-proportional legs; unloading at a
demanding stop pays units x price. 300 starting credits, empty fleet, no
starting routes — the first act is the player's: draw a free line, buy a ship.
BigNum credits, greybox top bar + sidebar (SYSTEMS/FLEET/ECONOMY) + system
panel with modal draw mode, CRT overlay on F1.

## Roadmap

Core reset done. Next:

1. Playtest tuning
2. Ship fuel consumption (fuel's real purpose)
3. Dock queues
4. Contracts

## Definition of done

Every task ends with:

```
godot --headless --path . -s tests/run_tests.gd
```

printing `0 failure(s)`, plus a report: files touched, what changed and why,
test output verbatim, what was deliberately not done, open questions.
