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
