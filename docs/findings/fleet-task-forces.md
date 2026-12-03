# Fleet Task Forces: What Exists and What the Lineup Has to Change

**Date:** 2026-12-01 (tracked in #6600; design: https://claude.ai/artifact/Q5TW6SWejpgiTDHoi1aFD1)

A Task Force is a group of a fleet's ships that their owners station in a system, so ops there can field them without moving anything first. It is built around ships, not people, which is what separates it from a squadron. Read this before building the Task Force lineup, its event integration or its pages.

## What exists

- `FleetTaskForce`: name, slug, descriptions, lexorank order, optional `home_location`. `home_system` resolves a station or planet to its system; a system named as the home is its own system. Ops will be matched against that system.
- `FleetTaskForceVehicle`: a ship stationed (`accepted`) or asked for (`requested`). The owner stations their own ship at once; an officer's request waits for the owner. The ship must belong to an accepted member, be shared with the fleet (`FleetVehicle`) and not be on a wishlist.
- **One Task Force per ship per fleet**: a unique index on `(fleet_id, vehicle_id)`, requests included. This is an assumption, not a settled decision; relaxing it means dropping that index and the uniqueness validation.
- When the fleet stops seeing a ship (the owner leaves, unshares it or wishlists it), `FleetVehicle#withdraw_from_task_forces` removes its stationing.
- `fleet:task_forces:manage` for officers; reading needs only membership. Everything sits behind the `fleet_task_forces` flag.
- Notifications link to `/fleets/:fleet/task-forces/:slug/`, a route the frontend does not have yet.

## Why a Task Force lineup cannot simply reuse a flight

Squadron flights (`FleetSquadronFlight`) are the closest thing: a standing lineup of specific ships and seats, copied into an event team through `BuiltFromFlight` and `MissionTeams::Copier`. Four things tie them to squadrons:

1. **Usual crew is per squadron row.** `MissionSlotCandidate` (and `FleetEventSlotCandidate`) belong to a `fleet_squadron_membership`, not a fleet membership. A Task Force has no squadron, so "usually flown by" needs candidates keyed by fleet membership, or the Task Force lineup goes without them.
2. **The owner takes the pilot seat.** `MissionShip#ensure_pilot_seat` seats the ship's owner. A Task Force exists so somebody else can fly the ship; its pilot seat must start open.
3. **Flight ships come from squadron sharing.** `MissionShip#flight_ship_names_a_vehicle` checks `FleetSquadron.vehicle_ids_for`. A Task Force ship must instead be an accepted `FleetTaskForceVehicle`.
4. **The ship is lost on copy.** `fleet_event_ships` has `source_ship_id` but no `vehicle_id`, so an event built from a flight knows "an Odin", not whose. Keeping the vehicle helps flights too.

`mission_teams` has a `num_nonnulls(mission_id, fleet_squadron_flight_id) = 1` check constraint, and `MissionSlot#keep_flight_lead` / `#keep_ship_pilot` key on `flight.present?`. A third owner (`fleet_task_force_id`) has to be added to the constraint and to every `flight`-only branch.

## How the lineup and the events work now

- A Task Force owns a `MissionTeam` (`mission_teams.fleet_task_force_id`, the third owner in `mission_teams_one_owner`). `FleetTaskForce#sync_lineup!` keeps one `MissionShip` per accepted stationed ship; `FleetTaskForceVehicle` calls it whenever a ship is stationed, accepted or withdrawn. Ships whose model is not in the game yet stay out.
- Its seats list their usual crew by fleet membership: slot candidates name either a squadron row (flights) or a `fleet_membership_id` (Task Forces, and anything copied from one), never both. The pilot seat starts open. The lineup endpoints only sort and rename ships; seats are created, renamed, sorted and given their crew like a flight's.
- Fielding copies the usual crew into the event's seats, and an open event invites them as it does a flight's.
- `BuiltFromTaskForce` copies the lineup into an event or template team (`source_task_force_id`), leaving drydock ships behind. The copier now keeps `vehicle_id` on event ships for flights too; template copies keep the model only.
- `FleetEvent#linked_system` drives the suggestions: the team modals list Task Forces stationed in the event's system first, and the Task Force page offers upcoming events in its system first.
- `fleet_events.task_force_owners_attend` (default on) makes event ship cards show whether the owner has signed up.
- Owners get a `fleet_task_force_ship_fielded` notification once per event ship (`fleet_event_ships.owner_notified_at`), when the team is built on an open event or when a draft is published.
- Last fielded and the deployment log are derived from events (`FleetTaskForces::Fielding`), not stored.
