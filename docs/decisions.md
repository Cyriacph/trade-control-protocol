# Decisions (ADR log)

One line each. Do not re-litigate; add a new entry that supersedes.

- 2026-12-12 #001 sim purity: src/sim/ is RefCounted-only, headless-testable. Never import rendering into sim.
- 2026-12-12 #002 one scene: everything else is built in code. Keeps the repo pure text for AI review.
- 2026-12-12 #003 big numbers: custom BigNum (mantissa+exponent) from day one; doubles die near 1e15.
- 2026-12-12 #004 content is data: JSON in data/, loader fails loudly. No balance numbers in code.
- 2026-12-12 #005 presence required: no offline progress. Delta-clamped ticks; sleeping machine = sleeping galaxy.
- 2026-12-12 #006 desktop-first: gl_compatibility renderer; no HTML5 export (browser tab throttling fights the design).
- 2026-12-12 #007 zero addons in v0. Revisit test framework (GUT/gdUnit4) only when needed.
- 2026-12-12 #008 commits: conventional + "balance:" prefix for pure data tuning. Agent work on agent/* branches; main is protected after scaffold.
- 2026-12-12 #009 no license: private repo, commercial intent. Revisit before any public release.
- 2026-12-12 #010 tone: deadpan corporate cosmic horror. Flavor lives in data/flavor/.
- 2026-12-12 #011 GitHub bridge: AI connection has read access to this repo; commits are made locally by the human. AI reads repo state, writes code, hands over diffs.
- 2026-12-12 #012 crt overlay: phosphor effect (scanlines capped at 15% darkening, corner-only vignette, faint green tint) as a layer-100 CanvasLayer over the whole viewport; F1 (toggle_crt) shows/hides it, default ON; view-only, readability-capped.
- 2026-12-17 #013 macro map: the graph nodes are systems; planets are facility slots inside them. Edges (routes) exist between systems only.
- 2026-12-17 #014 researcher naming: system names come from CS researchers only (papers, proofs, algorithms). No founders, CEOs, co-founders, capital. Pool in data/names.json.
- 2026-12-17 #015 retro-terminal art: green/amber phosphor terminal look; resources are shapes (ore = diamond, food = hexagon), never colors.
- 2026-12-17 #016 ships render as heading triangles (tip forward along travel direction), unmistakable heading.
- 2026-12-17 #017 facilities/slots/modifiers economy: a planet's facility output is its base rate times the planet type's modifier for that facility; slots cap how many facilities a planet hosts.
- 2026-12-17 #018 git is human-only: no git commands unless the owner explicitly authorizes git per session; the human reviews, commits, and pushes. Supersedes the agent-branch workflow in #008.
- 2026-12-17 #019 PROJECT.md is the read-first entry document for any session.
- 2026-12-17 #020 crt overlay v2: scanlines pronounced (darkening cap 15% -> 30%) so the frame reads as horizontal lines, plus a soft bright sweep bar drifting down the screen once per 6 s. Supersedes the "no sweep / 15% cap" caps in #012; vignette, tint, F1 toggle, and layer-100 full-viewport wiring unchanged.
- 2026-12-17 #021 crt overlay fix: the ColorRect never covered the viewport (anchors don't resolve with a CanvasLayer parent, rect stayed 0x0 and the overlay drew nothing). Size it explicitly to the visible rect and re-fit on window resize.
- 2026-12-17 #022 ultraviolet-void art pass: palette centralized in src/render/palette.gd (art constants, not balance data) — state = periwinkle #a9b6ff, money/motion = coral-pink #ff4d8f, void #090912; supersedes the green/amber terminal palette. Static seeded starfield (seed 42, ~220 stars, 70/25/5 dim/bright/tint) as player reference points — no twinkle, no parallax. CRT upgraded to barrel curvature + RGB aperture mask + chromatic fringing + brightness compensation, superseding the #020 sweep; flicker and noise remain forbidden (readability law).
- 2026-12-17 #023 renderer fixes: starfield keep-out zones (90 px around system nodes, 28 px around route segments, top-left 340x110 HUD block), rejection-sampled deterministically from live economy state with seed 42; starfield is monochrome (STAR_DIM/STAR_BRIGHT only) — color is information, only game objects are colored; resource glyphs are unmistakable shapes only (ore = diamond, food = hexagon, STATE color, left of node); route lines are trimmed to the ring edges (start/end at node center ± ring radius along the route direction).
- 2026-12-17 #024 no draw-time color transforms (channel clamping turned STATE periwinkle into white — root cause of the "white dots"); Palette.boosted() removed, raw constants used at draw time, palette values are the only place brightness lives; resource glyphs offset -12 px vertically so they sit upper-left of the node, clear of the route axis.
- 2026-12-21 #025 UI shell: paradox-style shell built from native Controls in code under src/ui/ (one scene stands, #002); CanvasLayer at layer 50, below the CRT overlay (100); panel law = VOID background, 1px STATE border, mono SystemFont, uppercase headers, MONEY only for costs and things that pay; top bar, outliner, system panel, economy tabs (RESOURCES table + credits GRAPH), MENU popup; explicit rects re-fit on resize (#021); supersedes the minimal HUD (src/ui/hud.gd removed).
- 2026-12-21 #026 facility building live: economy.can_afford (exact BigNum compare) + economy.build_facility (slots, costs, planet-type modifiers; fails loudly with push_error); the only mutation path for facilities; the UI calls economy methods and never mutates state directly.
- 2026-12-21 #027 credits graph sampled every 5 s of game time, last 120 samples kept, custom Control._draw (STATE line on VOID, faint MONEY gridlines); top-bar income estimate is a trailing 10 s window of credit flow.
- 2026-12-21 #028 selection + tooltips: click within 30 px of a system center selects (outliner rows too), empty space deselects; selection renders as a second MONEY ring just outside the STATE ring and refreshes the system panel; tooltips on everything, generated from data/*.json in deadpan corporate voice (facility display names are uppercased facility ids — facilities.json has no name field).
- 2026-12-21 #029 no pause from menus (presence law #005): the MENU popup, its options, and fullscreen never stop the sim; "get_tree().paused" appears nowhere in src/ or tests/.
