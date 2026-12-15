# Place what sits on a swapped-in part from the part's own port transforms

Working plan for #6016. Decisions live in the issue body. Deleted before the PR merges.

## Goal
In the loadout preview, a swapped-in turret, gimbal or rack carries its guns, missiles and sub-parts on its own `hardpoints.json` ports, and the stock part keeps the ship file's nested ports.

## Open questions
- None.

## What changed

### Phase 1 — Serve part ports
1. Make sure the item views import stores `hardpoints.json` for turrets, gimbals, missile racks and bomb racks. It should already, because `@hull` holds for any `Component`. Add a test with a part that has no `holo_hull`.
2. Update the `Component#hardpoint_transforms` comment: the data is no longer module-hull-only.
3. Add a batch endpoint that returns the port lists of the given component `sc_key`s as `ModelLoadoutPreviewPort` entries, as decided in the issue. Then regenerate the schema and Orval clients.

### Phase 2 — Place children from the part's ports
1. Fetch the ports of the refitted parts in view through the batch endpoint. In `loadoutPreview.ts` `build`, when a slot's part is refitted and has its own ports, take its children from `portTree(part ports)` instead of `node.children`.
2. Below a refitted part, chain each child's own file. The ship file's nested ports apply only while every part above is stock.
3. A refitted part without a file stays as today: the loadout's own slots only, matched by name against the stock children.
4. `defaultItem` is empty in part files, so no defaults are drawn under a swapped part; only the loadout's slots fill it.

## Intent Verification

- [ ] **Import stores a part's file**: running the item views import on a turret/gimbal/rack fills its `hardpoint_transforms`
- [ ] **Swapped part places its children**: a gimbal or turret swapped in for one with differently named ports shows its gun in the preview, on the new part's port
- [ ] **Stock part unchanged**: the stock fitting renders from the ship file as before, so a pixel diff against main on a stock Gladius and a stock Hammerhead shows no change
- [ ] **No file, no change**: a refitted part without a file (e.g. `mrck_s04_misc_starlancer`) behaves as today

## Key files

| File | Role |
|------|------|
| `app/jobs/sc_data/item_views_import_job.rb` | Maps `hardpoints.json` → `hardpoint_transforms` for components |
| `app/models/component.rb` | `hardpoint_transforms` accessors (`ComponentHardpointTransforms`) |
| `app/controllers/api/v1/models_controller.rb` | `loadout_preview`, `module_hulls` (only parts with a `holo_hull`) |
| `app/views/api/v1/models/loadout_preview.jbuilder`, `_port.jbuilder` | Preview payload, port shape |
| `app/api_components/v1/schemas/models/loadout_preview/` | OpenAPI schemas |
| `app/api_components/v1/schemas/loadouts/loadout_component_ref.rb` | Part ref with `scKey`/`holoUrl` |
| `app/frontend/frontend/utils/loadoutPreview.ts` | `portTree`, `build` (refitted parts use stock children, `:349-374`) |
| `app/frontend/shared/components/HoloViewer/mounts.ts` | Mounts compose parent × child |
| `test/jobs/sc_data/item_views_import_job_test.rb` | Import tests |
| `test/integration/api/v1/models_loadout_preview_test.rb` | Endpoint tests |
| `app/frontend/frontend/utils/loadoutPreview.spec.ts` | "leaves the stock part's defaults off a refitted part" (`:178`) |

## Not in scope (deferred)
- None yet.

## Discovery Log

- **2026-12-13** Initial research. Parts are `Component`s (`turret`, `weapon_mounts`, `missile_racks`, `bombcompartments`). The import accepts their file without a holo hull. The endpoint only serves component ports for module hulls. The client builds a refitted part's children from the ship file's stock children, so a part whose ports are named differently shows bare. Mount transforms are already parent-relative, so a part file's ports drop in as the node's children.

- **2026-12-15** The import stores a turret's file unchanged; a test pins it. Rails snake-cases query params, so the endpoint reads `sc_keys` for the declared `scKeys`. `GET /components/ports` serves the ports; `usePartPorts` fetches them for the refitted parts and those below, and `loadoutMounts` builds those parts' children from them.

## Progress
- [x] Phase 1
- [x] Phase 2
