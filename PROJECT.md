# PROJECT.md — Trade Control Protocol (TCP)

Read this first. Then read AGENTS.md, docs/design.md, docs/ledger.md, and
docs/decisions.md, in that order, before writing a single line of code.

## What this is

TCP is a slow, presence-required incremental logistics game: draw routes
between systems, buy the ships that fly them, and watch a graph of your own
making congest and compound. No clicking, no offline progress — the galaxy
only moves while the game runs. Systems are the graph nodes; planets are
facility slots inside them. The tone is deadpan corporate cosmic horror, and
system names come from computer-science researchers (papers, proofs,
algorithms — never founders, CEOs, or capital).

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
| data/ | all content: systems, resources, facilities, planet types, names, flavor |
| tests/ | headless test runner (tests/run_tests.gd) |
| docs/ | design (design.md), concept map (ledger.md), decision log (decisions.md) |
| AGENTS.md | architecture and style law |

## Current state

v0.0.1 — network slice: five systems (Euler, Dijkstra, Knuth, Turing, Noether),
an inherited Euler–Dijkstra corridor with two starter ships, player-bought
runtime routes, distance-based route fees and ship legs, facility slots on
planets, contracts and solar credit generation, BigNum credits, retro-terminal
HUD and map, CRT overlay on F1.

## Roadmap

Done: facility construction projects (sites absorb depot stock, credits are
the order fee), buy-ship (shuttles purchasable per existing route from
data/ships.json), payment v2 (contracts, solar farms, depot caps), and network
v1 (five systems, player-created routes, distance-proportional cost and travel).

Next: dock queues. Contracts are already in the current baseline under payment
v2; future contract expansion is unscheduled.

## Definition of done

Every task ends with:

```
godot --headless --path . -s tests/run_tests.gd
```

printing `0 failure(s)`, plus a report: files touched, what changed and why,
test output verbatim, what was deliberately not done, open questions.
