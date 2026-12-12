# Place items by hand in an inventory's 3D view

Working plan for #6738. Decisions live in the issue body. Deleted before the PR merges.

## Goal
A player can drag the crates and modelled items in an inventory's 3D view to a valid spot, turned either way on the floor. The spots are saved per stock position and anything without a saved spot is packed automatically around them.

## What changed

### Phase 1: Storage and API
1. Migration: `placements jsonb NOT NULL DEFAULT []` on `inventory_positions` and `fleet_inventory_positions`.
2. `InventoryLayout` model service: replaces every position's placements in one transaction from a list of `{positionId, hold, x, y, z, rotated, size}`, after validating the shape (non-negative integers, a size, a position of this inventory).
3. `PUT …/stock-layout` on hangar, fleet and vehicle inventories (`InventoryScoped::StockActions#layout`), authorized like a stock update. It returns 204.
4. The stock index (`_stock_position`) renders `placements`.
5. Components: `InventoryStockPlacement`, `InventoryStockLayoutInput`.

### Phase 2: Frontend packing
1. `load.ts`: goods carry the position ids behind them. Requests carry `positionId` so each crate knows its position. Lumped gear has none.
2. `shared/utils/CargoContainers.ts`: `fitsAt` checks a spot (inside, free, supported) and marks it, using the same rule as `placeInGrid`.
3. Viewer: a `placements` prop of pinned crates, placed first (lowest first) where they still fit and match a requested crate of their position and size. Everything else is auto-packed around them.

### Phase 3: Dragging
1. Viewer `arrangeable` mode (single ship or room with holds only): pick up a crate with nothing on it. It follows the pointer across the hold floor, lands on top of whatever is there, and is tinted by whether the spot is valid. R or a button turns it. Dropping it on a valid spot emits `arrange` with every crate's spot, so the drawn layout is pinned as the player sees it.
2. A reset button clears the layout.
3. The pages (hangar inventory, fleet inventory, ship cargo) pass `placements`, `arrangeable` (from the write permission) and save through the generated mutation.
4. Translations in every locale.

## Intent Verification

- [ ] Dragging a crate to a valid spot keeps it there after a reload.
- [ ] An invalid spot (overlap, overhang, outside) cannot be dropped.
- [ ] Unplaced stock is packed around placed crates.
- [ ] A withdrawal or module change falls back to automatic packing for stale placements without hiding anything.
- [ ] Fleet members who cannot edit stock cannot arrange it (API 403/404, no controls).

## Key files

| File | Role |
|------|------|
| `app/controllers/concerns/inventory_scoped/stock_actions.rb` | stock endpoints shared by the three inventory families |
| `app/views/api/v1/shared/_stock_position.jbuilder` | stock index row |
| `app/frontend/shared/utils/CargoContainers.ts` | grid rule |
| `app/frontend/frontend/components/CargoGridViewer/index.vue` | packing and rendering |
| `app/frontend/frontend/components/Logistics/InventoryCargoGrid/` | inventory view and load |

## Discovery Log

- **2026-12-12** Checked on the worktree dev server against a measured room: pick, green and red ghosts, drop, reload and reset all behave. Aiming at the floor put the ghost far behind the pointer over tall stacks, so the drag aims at the top surface under it.
- **2026-12-12** Initial research. The grid draws containers, not positions, so placement is per crate (decided in the issue). Holds can be turned, so dragging works in the hold's local frame and picks with a ray against each crate's box rather than against the instanced meshes.

## Progress
- [x] Phase 1
- [x] Phase 2
- [x] Phase 3
