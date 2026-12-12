# Trade Control Protocol

> An incremental game about the transport layer of a galaxy.
> **Status:** v0.0.1 — home-system slice. Everything is subject to becoming fun.

TCP is a slow, presence-required logistics game: draw routes between worlds, buy
the ships that fly them, and watch a graph of your own making congest and compound.
Theorems are walls. The map is a projection. The client is hungry.

- No clicking. No offline progress: the galaxy only moves while the game runs.
- Desktop-first (Windows / macOS / Linux), Godot 4. Steam, someday.

## Run it

1. Install Godot 4.5-stable (or newest 4.x stable) from godot.org.
2. Import this folder in Godot, open the project.
3. Press F5.

## Test it

```
godot --headless --path . -s tests/run_tests.gd
```

CI runs lint + tests on every push and PR.

## Repo map

| Path | What it is |
|---|---|
| src/sim/ | headless economy: pure logic, no rendering |
| src/render/ | map, ships, fog |
| src/ui/ | HUD, capture log, contracts |
| data/ | all content: planets, resources, flavor |
| docs/ | design (GDD), ledger (concept map), decisions (ADR log) |
| AGENTS.md | house rules for AI collaborators |

## Workflow

- agent/* branches for AI work, feature/* for human work.
- Conventional commits; "balance:" for pure data tuning.
- A pull request is reviewed by playing it.
