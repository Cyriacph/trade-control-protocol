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
Two systems (Euler ore <-> Dijkstra food) linked by one route, facility slots
on their planets, ships hauling both directions, contract and solar credits
accruing. Ultraviolet-void map with CRT overlay and no floating node glyph row,
plus a greybox UI shell built in code (layout v4, decisions #044/#045/#048):
full-width 40px macro graph bar (MENU, credits + income estimate, fleet ships,
systems, routes), and a left menu rail with flyout submenus (SYSTEMS / FLEET /
ECONOMY / CONTRACTS — systems list, fleet management, credit metrics, and
contract offers/active progress). NEW ROUTE remains disabled until route
drawing exists. Clicking a system opens a closable floating panel with STOCK,
PRODUCTION (default), and PROJECTS tabs: depot rows, planet slots and build
buttons including SOLAR FARM, and live construction progress/stall state.
Temporary menus overlay the map, and a MENU popup holds CRT, fullscreen, and
quit. The right side is reserved for the system info panel. Next: dock queues
and functional route drawing.
