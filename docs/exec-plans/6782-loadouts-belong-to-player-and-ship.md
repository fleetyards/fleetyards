# Loadouts belong to the player and a ship, not to a hangar vehicle

Working plan for #6782. Decisions live in the issue body. Deleted before the PR merges.

## Goal
A loadout is owned by a user and a model; a vehicle points at the loadout it flies.

## Open questions
- None.

## What changed

### Phase 1 — Schema
1. `vehicle_loadouts.user_id`, `vehicle_loadouts.model_id` (backfilled from the vehicle, not null, FKs)
2. `vehicles.active_loadout_id` (FK, nullify), backfilled from `vehicle_loadouts.active`
3. Clashing names per (user, model) get a number; unique index moves to (user_id, model_id, name)
4. `vehicle_id` nullable and ignored, `active` ignored; both dropped in a later release

### Phase 2 — Models
1. `VehicleLoadout` belongs to user and model; fit checks read `model`; no `public_by_default?`
2. `Vehicle belongs_to :active_loadout`; must be the owner's loadout for its model; cleared on model change
3. Loadout writes touch the vehicles flying it; destroy clears their pointer
4. `User has_many :vehicle_loadouts`; vehicle deletion no longer deletes loadouts
5. `LoadoutStat`, `LoadoutStatsJob`, `VersionedItem`, fitted SQL on `active_loadout_id`

### Phase 3 — API
1. `/loadouts` (index by `modelId`, show, create, update, destroy, slots, problems)
2. `/vehicles/:id/loadouts` keeps working: lists the owner's loadouts for the vehicle's model; `activate` sets the pointer
3. Public hangar loadout page finds the owner's public loadout for the vehicle's model
4. Schema: `modelId`, `active` only in the vehicle context

### Phase 4 — Frontend
1. Regenerate clients, fix types
2. Hangar loadout copy says loadouts are shared between ships of the same model

## Intent Verification
- [ ] Creating a loadout through `/loadouts` with only a `modelId` works without a vehicle
- [ ] Migrated loadouts keep their vehicle's active pointer and public flag
- [ ] Two vehicles of one model see the same loadouts and can fly different ones
- [ ] Deleting a vehicle keeps its loadouts; deleting the account erases them
- [ ] Plaque, public hangar and fleet events show the active loadout

## Key files

| File | Role |
|------|------|
| `app/models/vehicle_loadout.rb` | The loadout |
| `app/models/vehicle.rb` | Active pointer, fitted figures |
| `app/models/loadout_stat.rb` | Stats per fitting |
| `app/controllers/api/v1/vehicle_loadouts_controller.rb` | Hangar loadouts |
| `app/controllers/api/v1/public/vehicle_loadouts_controller.rb` | Public loadout page |

## Not in scope (deferred)
- **Drop `vehicle_loadouts.vehicle_id` and `active`** — needs a release that ignores them first. Filed as #6785.

## Discovery Log
- **2026-12-16** Initial research and plan creation
- **2026-12-16** Migration checked on a scratch database: clashing names renamed oldest-first, active pointers kept, ownerless loadouts dropped
- **2026-12-16** Switching the flown loadout is versioned on the vehicle (`active_loadout_id` in its paper_trail list) rather than on the loadouts

## Progress
- [x] Phase 1
- [x] Phase 2
- [x] Phase 3
- [x] Phase 4
