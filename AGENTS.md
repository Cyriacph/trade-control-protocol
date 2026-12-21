# AGENTS.md — house rules for anyone (or anything) that writes code here

## Architecture
1. src/sim/ is pure: RefCounted classes only, no Node, no scene, no rendering.
   The economy must run headless and be testable from tests/.
2. src/render/ and src/ui/ read sim state; they never own it and never mutate it.
3. One scene (src/main/main.tscn). Build UI in code, not in the editor.
4. All content is JSON in data/. No balance numbers in code. Loader fails loudly.
5. All money/quantities use src/sim/bignum.gd. Never store economy state as float.

## Style
- GDScript 4, tabs, gdlint-clean (CI enforces). Run gdformat before committing.
- Name things after what they mean in the fiction, not in the math.

## Workflow
- Git is human-only: no git commands unless the owner explicitly authorizes
  git in the session. The human reviews, commits, and pushes; agent output
  is uncommitted working-tree changes.
- Conventional commits: feat, fix, chore, docs, test, balance.
- CI green before review. A PR is reviewed by playing it.

## Voice (anything player-facing)
- Deadpan corporate. The universe is a workplace. The Client is a customer.
- Never explain a joke. Never name a theorem before the player has hit it
  as a mechanic (docs/ledger.md is the map).
- Scout logs read like telemetry, not prose.
- System names come from CS researchers only (papers, proofs, algorithms);
  never founders, CEOs, co-founders, capital. Pool: data/names.json.
- Art is green/amber retro terminal; resources are shapes (ore = diamond,
  food = hexagon), never colors.
