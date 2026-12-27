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
- Economy (macro): systems are the graph nodes, each with a position, a demand
  table, and planets that are facility slots. A facility's output is its base
  rate times the host planet type's modifier (mine on mineral, farm on agri).
  Ships carry stock along routes between systems and sell at systems whose
  demand includes the cargo; back-haul loading on the return leg. Planet
  levels grow with deliveries; growth creates demand.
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
  only currency for building and investing. One global number.
- ASSETS: ships and facilities, bought with credits. The engines of production
  and motion — you own what moves and what makes.
- CUSTODY: commodities held in system depots, never owned. Converted to
  credits on delivery to demand. Everything else is spatial.

Law: "You own what moves and what makes; you never own what is made."

Building conditions: credits (order fee) + free slot + depot stock of the
build resource.

## Projects

Construction is an order, not an install. The order fee is paid in credits;
the site then absorbs build resources (build_requires, at build_rate
units/s — data/facilities.json) from the system depot until the facility
completes. Credits are the fee; the depot pays the physical cost. A site
whose depot runs dry stalls: progress freezes, no error is raised, the
progress bar turns ALERT red. Every unit of ore a site absorbs is a unit a
ship could have sold instead — the sell-or-build tension is the core loop.
Ore is the v1 construction commodity; proper construction commodities
(alloy etc.) arrive with the refinery era.

## Demo scope (current milestone)
Two systems (Euler ore <-> Dijkstra food) linked by one route, facility slots
on their planets, ships hauling both directions, credits accruing. Ultraviolet-void
map with CRT overlay, plus a greybox UI shell built in code (layout v4,
Stellaris structure, decisions #044/#045): full-width 40px macro graph bar
(MENU, credits + income estimate, fleet ships, systems, routes), a left menu rail
with flyout submenus (SYSTEMS / FLEET / ECONOMY — systems list, fleet management,
credits graph + delivered; commodity detail stays in system popups), and a disabled
NEW ROUTE placeholder until route drawing exists. Clicking a system opens a closable floating management
popup (depot stock, production, demand, planets, facility usage, slots, build
buttons). Temporary menus overlay the map; a persistent issue log remains
bottom-right (UI-detected events: purchases, orders, construction completion,
stalls, declined orders), and a MENU popup holds CRT, fullscreen, and quit.
Facility building is live: spend credits on planet slots, output scales with
planet-type modifiers. Next: dock queues and functional route drawing.
