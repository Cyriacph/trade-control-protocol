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
- Economy (macro): systems are the graph nodes, each with a position, a
  per-resource depot cap, and planets that are facility slots. A facility's
  output is its base rate times the host planet type's modifier (mine on
  mineral, farm on agri). Ships carry stock along routes between systems.
  Matching contract unloads advance the contract and bypass stock; all other
  unloads enter capped destination stock. Back-haul loading uses the same
  contract-first rule.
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

- CREDITS: the only global resource, paid by completed contracts and owned
  generation; the only currency for building and investing. One global number.
- ASSETS: ships and facilities, bought with credits. The engines of production
  and motion — you own what moves and what makes.
- CUSTODY: commodities held in system depots, never owned. Matching contract
  unloads bypass stock; other unloads enter capped depots. Everything else is
  spatial.

Law: "You own what moves and what makes; you never own what is made."

Building conditions: credits (order fee) + free slot + depot stock of the
build resource.

## The Network

Routes are player-drawn pairs bought with credits; distance sets both cost and
travel time; geography is throughput. The constant-leg abstraction is superseded.
The Euler–Dijkstra corridor and its two starter ships are inherited. Every new
corridor is created through the selected system's CONNECT tab, starts with zero
ships, and requires an ADD SHIP purchase before it can haul. Route cost is
`max(min_cost, cost_per_px * px_distance)` from data/routes.json; hull speed is
px/s from data/ships.json, so one-way leg time is `px_distance / speed`.

Five systems form the current graph. Euler, Knuth, and Noether produce ore;
Dijkstra and Turing produce food. Contract offers target resources a destination
does not produce; standing demand remains removed. The map draws the runtime
route list, and FLEET lists every route with its length, ship count, and ADD SHIP
control, including corridors that do not yet have ships.

## Payment

Credits come from completed contracts and owned generation. Standing demand is gone. Contracts are the Client's voice, delivered as paperwork.

Open offers name a resource, units, destination, and fixed reward. Version 1
has no deadlines and allows one active contract. Open offers replenish on the
data-driven regeneration cadence; completion pays the reward and generates a
replacement. Matching unloads reduce remaining units and never enter stock.
Solar farms add their data-driven `credit_rate`, scaled by planet type, directly
to credits each tick.

## Projects

Construction is an order, not an install. The order fee is paid in credits;
the site then absorbs build resources (build_requires, at build_rate
units/s — data/facilities.json) from the system depot until the facility
completes. Credits are the fee; the depot pays the physical cost. A site
whose depot runs dry stalls: progress freezes, no error is raised, the
progress bar turns ALERT red. Every unit of ore a site absorbs is a unit a
ship could have delivered against a contract instead — the contract-or-build
tension is the core loop.
Ore is the v1 construction commodity; proper construction commodities
(alloy etc.) arrive with the refinery era.

## Demo scope (current milestone)
Five systems (Euler/Knuth/Noether ore; Dijkstra/Turing food) with facility slots,
one inherited Euler–Dijkstra route and two starter ships, player-bought runtime
routes, distance-proportional travel, contract and solar credits accruing. The
map has no floating node glyph row. The greybox UI shell (layout v4, decisions
#044/#045/#048/#049) keeps the full-width 40px macro graph bar (MENU, credits +
income estimate, fleet ships, systems, routes) and left menu rail with flyout
submenus (SYSTEMS / FLEET / ECONOMY / CONTRACTS). FLEET shows every runtime
route, its px length, ship count, and ADD SHIP button. NEW ROUTE opens the
selected system's CONNECT tab.

Clicking a system opens a closable floating panel with STOCK, PRODUCTION
(default), PROJECTS, and CONNECT tabs: depot rows, planet slots and build buttons
including SOLAR FARM, live construction progress/stall state, and corridor
surveys with data-driven fees. Temporary menus overlay the map, and a MENU popup
holds CRT, fullscreen, and quit. The right side is reserved for the system info
panel. Next: dock queues. Contracts are already current under payment v2.
