# Redesign the ship detail page

Working plan for #6553. Decisions live in the issue body. Deleted before the PR merges.

## Goal

With `ship_detail_redesign` on, `/ships/:slug` shows the approved stage-first layout at every width, including a to-scale blueprint that is rendered from the 3D model where one exists. With the flag off, nothing changes.

## Approach

- **Swap only the hero.** `pages/ships/[slug]/index.vue` keeps its script: modules, holo state, model states and meta. With the flag on, its hero and hardpoints block (the first root `.row`) is replaced by `<ShipDetail>`. The lists below (paints, modules and the rest) are shared by both layouts.
- **One DOM order, CSS grid per width.** `ShipDetail` places header, stage, figure strip, actions, blueprint, performance, services, owners, crew and hardpoints as grid items. On tablet and up, header, actions and strip sit over the stage area. Below the ultrawide breakpoint the hero and rail wrappers are `display: contents`; at ultrawide they become two columns of their own.
- **Performance.** `Hardpoints` teleports its summary figures into a target the layout provides (`summaryTarget` prop). Advanced cards stay inside `Hardpoints`.
- **Blueprint.**
  - Fleetchart views (top, port, front, rear) laid out at one px-per-metre scale by a pure layout function. A band at desktop and ultrawide, a stack below.
  - With a 3D model, an off-screen `HoloViewer` loads the hull plus loadout mounts. A new exposed `captureBlueprint()` renders orthographic top, side, front and rear images, along with the projected position of every mount. Those replace the fleetchart images and feed the Show markers.
- **Highlighting.** The Show toggles map loadout slot categories to marker points and to hardpoint ids. `Hardpoints` takes a `highlighted` set, provided to `BaseItem` the same way as `hardpointsChanged`.

## What changed

### Phase 1 — Flag and switch
1. `config/feature_flags.yml`: `ship_detail_redesign`, then regenerate the schema.
2. The page renders `ShipDetail` instead of the hero when the flag is on.

### Phase 2 — Layout and stage
1. `components/Models/ShipDetail/index.vue`: the grid and the breakpoints.
2. Stage, header, actions, figure strip and services components.
3. `Hardpoints`: `summaryTarget` and `highlighted` props.

### Phase 3 — Blueprint
1. `ShipDetail/Blueprint/layout.ts`: band and stack layouts at one scale, with a spec.
2. Static blueprint from the fleetchart images.
3. `HoloViewer/blueprint.ts`: orthographic capture and mount projection, with a spec. `captureBlueprint` is exposed.
4. Loadout picker (stock plus each owned vehicle's active loadout), Show toggles, markers and row highlighting.

### Phase 4 — Specs, lint, review

## Intent Verification

- [ ] Flag off: the current page is unchanged (existing page spec still green).
- [ ] Flag on: the stage, actions (including Availability), strip, blueprint and hardpoints render at phone, tablet, desktop and ultrawide widths.
- [ ] All blueprint views share one scale; dimension lines show the model's length, beam and height.
- [ ] A ship with a 3D model shows captured views with markers; one without shows fleetchart images and no toggles.

## Key files

| File | Role |
|------|------|
| `app/frontend/frontend/pages/ships/[slug]/index.vue` | Page; switches the hero on the flag |
| `app/frontend/frontend/components/Models/ShipDetail/` | New layout and parts |
| `app/frontend/frontend/components/Models/Hardpoints/index.vue` | Summary teleport, highlighted rows |
| `app/frontend/shared/components/HoloViewer/index.vue`, `blueprint.ts` | Orthographic capture |
| `app/frontend/frontend/utils/loadoutPreview.ts` | Mounts for the capture |
| `config/feature_flags.yml` | Flag |

## Not in scope (deferred)

- None yet.

## Discovery Log

- **2026-11-28** Collapsed hardpoint groups list summary rows (`Summary/Row`), not `BaseItem`. Both now take the highlighted set, so a marked part lights up either way.
- **2026-11-28** `Hardpoints` keeps computing the summary figures and teleports them (`Teleport defer`) into the layout's performance slot. Advanced cards stay inside `Hardpoints`, in the rail.
- **2026-11-28** Initial research and plan. Holos keep the game frame: length on z, nose towards -Z, up +Y. Mount groups carry `userData.mountId` (the slot path) under the framed model scene. Saved loadouts belong to hangar vehicles, so the picker lists the reader's vehicles of this model.

## Progress

- [x] Phase 1
- [x] Phase 2
- [x] Phase 3
- [ ] Phase 4 (specs and lint done; review and an in-browser check outstanding)
