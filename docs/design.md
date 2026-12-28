# Trade Control Protocol — Design (v0, condensed)

> This file is the memory of the design conversation. Update it when the design moves.

## Pitch
A presence-required incremental logistics game: draw routes between worlds, buy the
ships that fly them, and watch a graph of your own making congest and compound.
No clicking, no offline progress: the galaxy only moves while the game runs.
Desktop-first (Godot 4), Steam someday.

## Pillars
1. Everything is transport. The only verb is routing cargo; all systems consume it.
2. Theorems are walls. Concepts (planarity, edge coloring, flow) appear as economic
   pressure before any text names them. See docs/ledger.md for the concept map.
3. Every era is a subtraction. Each dimension removes a constraint the player believed in.

## Core loop
Draw lines, buy ships, satisfy demand. Production fills depots; lines move one
resource each; deliveries pay; ships cost credits; geography decides everything.

## The era ladder
- 1D: one line A<->B, the ore/food loop. The line saturates; the player must expand.
- 2D: planar routing. Crossing penalties are money. E <= 3V-6 as a felt wall.
- 3D REVEAL: the player was in 3D all along; the 2D view was one orthographic
  projection. Phantom crossings resolve by flipping views (XY / XZ / YZ).
- 4D: time slots. Congestion migrates from space into the schedule.
  Edge coloring, deadlock, starvation: an OS course wearing a hat.
- Gates: routes become wormholes (edge contraction). Distance dies; topology and
  time remain. The Weave: the network itself as the final megastructure.
- Endgame antagonist: the expansion of space. Answered by density and gates.

## Systems
- Economy (macro): systems are the graph nodes, each with a position, a produces
  table, a demands table, and a depot stock (cap 200 per resource, production
  idles at full). Systems produce and demand directly — no slots, no modifiers.
  Demand drains stock continuously and unpaid: consumption, not income. Routes
  are free player-drawn lines of 2–6 stops carrying ONE resource each; ships are
  bought per route (cost from data/ships.json) and shuttle the stops, reversing
  at the termini. At each stop a ship unloads first (paid units x price, only
  where the stop demands the resource) then loads (only where the stop produces
  it). Leg time is px distance / hull speed: geography is throughput. Removing a
  route sells its ships back at half cost (ASSET RECOVERY).
- Fog of war: the map renders only where charted. Scouts are ships that chart
  corridors (lines, not discs). Light-lag: distant telemetry arrives late.
- Scanner tiers gate fog strata; built from exotic resources (a separate resource
  family from bulk; two economies cross-fed by the network).
- Research: labs are orbital buildings fed by cargo streams (no click-to-research).
  Branches: propulsion, sensors, industry, physics, xenology (unlocks at contact).
- The Client (spoiler-gated): discovered mid-game at a "node that is not a world".
  Pays absurdly well. Invoices become quotas; missing a quota marks a node as
  collateral, then it is eaten (node deletion: its edges die, regions can
  disconnect). While fed, it holds the galaxy together against expansion.
  Prestige: it eventually eats the galaxy and carries you to the next.
- Naming/voice: deadpan corporate. The Client is "Client Zero". Scout logs read
  like packet capture ("region does not close"). Never explain the joke.

## The Corporate Ledger

Three entries, one law. Ownership is the whole interface: the top bar shows
owned things only.

- CREDITS: the only global resource. Earned only by satisfying demand; the
  only currency for investing. One global number.
- ASSETS: ships, bought with credits. The engines of motion — you own what moves.
- CUSTODY: commodities held in system depots, never owned. Converted to
  credits on delivery to demand. Everything else is spatial.

Law: "You own what moves; you never own what is made."

Route conditions: none — lines are free. Ship conditions: credits + an existing
route. Color law: resources are shapes in tables and slots, but each route
carries its resource's color on the map and on its tags — color is information,
one hue per resource, from data/resources.json.

## Demo scope (current milestone)
Four systems (Euler ore, Dijkstra food, Turing fuel, Shannon ore) producing and
demanding directly, depot cap 200, 300 starting credits, no starting routes, no
starting ships. The first act is the player's: select a system, NEW ROUTE, click
stops on the map, DONE — the line is free; then buy ships in the FLEET tab.
Routes render as polylines in their resource colors; ships shuttle the stops and
pay on delivery to demand. Greybox UI shell built in code plus one scene
component: top bar (MENU, CR + rate, FLEET, DELIVERED), left sidebar (SYSTEMS /
FLEET / ECONOMY tabs: system list, route rows with ADD SHIP and REMOVE, resources
table + credits graph), system panel (PRODUCES / DEMANDS / STOCK + draw mode),
and a MENU popup (CRT, fullscreen, quit). Next: playtest tuning.
