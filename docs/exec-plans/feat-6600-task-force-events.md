# Task Force lineups and event integration

Issue: #6600 (decisions live there). Background: `docs/findings/fleet-task-forces.md`.

## Scope

The remaining acceptance criteria of #6600:

- A Task Force has a lineup of its stationed ships with seats, edited like a flight's
- The pilot seat of a Task Force ship is not filled with the owner
- An event or template team can be built from a Task Force, copying its ships and seats
- An event in a system suggests the Task Forces stationed there
- Per-event switch for whether owners must attend
- Each ship records when it was last fielded (deployment log on the detail page)

## Approach

- `mission_teams.fleet_task_force_id` as a third owner (check constraint widened).
  `FleetTaskForce#team` creates it lazily and syncs one `MissionShip` per accepted
  stationed ship. Stationing/accepting adds the ship, withdrawing removes it, so
  the lineup cannot drift from what is stationed and has no "add ship" step.
- No slot candidates on a Task Force lineup: who flies is decided per op.
- `MissionShip`: a Task Force ship names an accepted vehicle of that Task Force;
  pilot seat created, never seated.
- `fleet_event_ships.vehicle_id`: the copier keeps the vehicle (flights too).
- `source_task_force_id` on `fleet_event_teams` and `mission_teams` (concern
  `BuiltFromTaskForce`); copying leaves drydock ships out. A template copy keeps
  the model only (template ships never name a vehicle).
- `fleet_events.task_force_owners_attend` (default true): event ship cards show
  the owner and whether they signed up.
- Last fielded: derived from events whose ships name the vehicle and whose start
  is past; deployment log = events with a team built from the Task Force.
- Suggestions: event payload exposes `linkedSystem`; the team modal offers
  Task Forces stationed there first.

## Phases

1. Backend lineup (migration, models, ships/slots endpoints, show payload)
2. Backend events (copy, source, vehicle on event ship, owner switch, last fielded, deployments)
3. Frontend lineup on the detail page
4. Frontend event team modal + template team modal + event ship owner badge + switch
5. Translations in all locales, schema, tests, review

## Progress

- [ ] 1
- [ ] 2
- [ ] 3
- [ ] 4
- [ ] 5

## Not in scope (deferred)

- Notifying owners when their ship is fielded
