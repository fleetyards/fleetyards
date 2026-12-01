# Fleet Task Forces: station sanctioned ships in a system for ops there

Working plan for #6600. Decisions live in the issue body. Deleted before the PR merges.

## Goal
A fleet can group its ships into Task Forces stationed in a system, field a Task Force's lineup on an event team, and see which ships are where.

## Open questions
- **Exclusivity**: one Task Force per ship, or can a ship sit in several (system plus formation)? Phase 1 assumes one per ship per fleet (unique index on `fleet_id, vehicle_id`) with an optional home; relaxing it is dropping that index.
- **Owner at the op**: may the org field a ship whose owner is not signed up? Decides whether event ships need a concrete `vehicle_id` with its own rules.
- **Scope of v1**: registry and lineup only, or also event suggestions by location and a "last fielded" date per ship?

## What changed

### Phase 1 — Model and sanctioning
1. `fleet_task_forces` table: fleet, name, slug, descriptions, optional `home_location_id` (a `Location`; `home_system` resolves a station to its system), lexorank like `FleetSquadron`
2. `fleet_task_force_vehicles`: task force, fleet, vehicle, status (requested/accepted), requested_by, accepted_at; ship must belong to an accepted member, be shared with the fleet (`FleetVehicle`) and not be `wanted?`; one per ship per fleet
3. Privilege `fleet:task_forces:manage` (officers; reading needs membership, like announcements), granted to existing officer roles by a data migration; `manage_task_forces` capability
4. Notifications `fleet_task_force_ship_requested` (owner) and `fleet_task_force_ship_accepted` (requester)
5. API v1: task forces CRUD + move; vehicles create (own ship → accepted, officer → requested), accept, destroy; behind the `fleet_task_forces` flag

### Phase 2 — Lineup
1. A Task Force owns a `MissionTeam` like `FleetSquadronFlight` (`create_team!`, lead slot)
2. `MissionShip` vehicle rules generalised from "flight" to "flight or Task Force": ship must be an accepted Task Force ship; no owner pilot seat for Task Forces
3. Ships and slots controllers mirroring `fleet_squadron_flight_ships_controller` / `_slots_controller`

### Phase 3 — Events
1. `BuiltFromFlight` generalised so an event/template team can be built from a Task Force
2. Event ships keep the concrete vehicle on copy (`fleet_event_ships.vehicle_id`) — flights benefit too
3. Event team source picker suggests Task Forces whose home system matches the event location's system

### Phase 4 — Frontend
1. Fleet Task Forces list grouped by system, detail page with lineup editor (reuse flight components)
2. Sanction / withdraw from the owner's fleet ship view; officer request + owner accept, notified like squadron ship requests
3. Translations in every locale by hand

## Intent Verification

- [ ] Officer creates "Task Force Nyx" with home system Nyx; it appears in the fleet's list under Nyx
- [ ] Owner sanctions their Odin; an officer's request for another ship waits until that owner accepts
- [ ] Lineup editor offers only accepted ships; no pilot seat is pre-filled with the owner
- [ ] Building an event team from the Task Force copies ships and seats, and the event ship still names the Odin
- [ ] An event located in Nyx lists Task Force Nyx first as a source
- [ ] All new strings exist in every locale

## Key files

| File | Role |
|------|------|
| `app/models/task_force.rb` | Existing vehicle ↔ hangar group join; the name clash |
| `app/models/fleet_squadron_flight.rb` | Pattern for a lineup-owning record |
| `app/models/mission_ship.rb` | Flight-only vehicle rules and owner pilot seat to generalise |
| `app/models/concerns/built_from_flight.rb` | Copies a flight into an event/template team |
| `app/models/fleet_squadron_ship_request.rb` | Request-and-accept pattern for an owner's ship |
| `app/models/fleet_squadron.rb` | Privileges, lexorank, slug patterns |
| `app/models/fleet_event_ship.rb` | Event ship; lacks `vehicle_id` |
| `app/models/location.rb` | `system_id` for the home system |
| `app/models/vehicle.rb` | Owner-private `location`; untouched |
| `app/controllers/api/v1/fleet_squadron_flight*_controller.rb` | API pattern |
| `app/frontend/frontend/pages/fleets/[slug]/squadrons/[squadron]/flights*` | Frontend pattern |

## Not in scope (deferred)
- None yet.

## Discovery Log

- **2026-12-01** Initial research and plan creation. Flights are a standing lineup of concrete vehicles copied into event teams; they cover the lineup half. Ordinary squadrons are exclusive per member, which is why the interim workaround uses a Team with Flights on. Event ships lose the vehicle on copy.
- **2026-12-01** Notification links point at `/fleets/:slug/task-forces/:slug/`, which the frontend phase adds; the flag keeps them from reaching anybody until then.
- **2026-12-01** Design mockups on Claude Design: https://claude.ai/artifact/Q5TW6SWejpgiTDHoi1aFD1 (overview by theater, Task Force detail, sanction dialog).

## Progress
- [x] Phase 1 — backend (this PR)
- [ ] Phase 2
- [ ] Phase 3
- [ ] Phase 4
