# Fleet awards: qualifications, commendations and parallel rank tracks for members

Working plan for #6609. Decisions live in the issue body. Deleted before the PR merges.

## Goal
Fleets define awards (qualifications, commendations, ranks on parallel tracks), award them to members, show and filter them in the member list, require them on event slots, and can opt in to showing them publicly.

## Open questions
- None.

## What changed

### Phase 1 — Award definitions
1. Migrations: `fleet_award_tracks` (fleet, name, position) and `fleet_awards` (fleet, kind enum `qualification|commendation|rank`, name, description, color, `fleet_award_track_id` nullable, position, `discord_role_id` nullable and unused for now, `symbol` from a Font Awesome allowlist, `catalogue_key` nullable). An ActiveStorage `icon`, which replaces the symbol.
2. Models `FleetAwardTrack` and `FleetAward`. A rank requires a track and the other kinds forbid one. Ranks are ordered by position within the track. Icon handling follows `FleetSquadron` (`no_vector_image`, `trim_attachment`).
3. Privileges: `fleet:awards:manage` (admin and officer by default) in `FleetRole::PRIVILEGE_GROUPS` and `CAPABILITY_PRIVILEGES` (`manage_awards`). A data migration grants it to existing officer roles, copying `grant_announcement_privileges_to_existing_roles`.
4. API v1 CRUD for awards and tracks: controllers, `FleetAwardPolicy`, routes in `fleets_routes.rb`, jbuilder views, `app/api_components` schemas plus a kind enum, integration and policy tests, factories.

### Phase 1b — Award catalogue
1. `FleetAwardCatalogue` defines qualifications, commendations and rank tracks by key, with symbol and kind. Their names and descriptions go in backend locales (all 7).
2. `GET /fleets/{slug}/awards/catalogue` returns the entries in the request locale, each with an `adopted` flag. `POST /fleets/{slug}/awards/adopt` takes `keys[]` and copies the awards (a track key copies its track and every step).
3. Tests: adopting twice creates nothing new, and adopting a track creates its steps in order.

### Phase 2 — Awarding members
1. Migration `fleet_membership_awards` (fleet_membership, fleet_award, awarded_by user, note, awarded_at, expires_at nullable).
2. Rules: a qualification is held once, a commendation can repeat, and a rank replaces the member's other rank on the same track inside one transaction under the fleet lock.
3. Endpoints to award and revoke on a member. Index of a member's awards. Tests.

### Phase 3 — Member list
1. Render awards on `_fleet_member.jbuilder` outside the cache block, preloaded through `ROSTER_PRELOADS`.
2. Ransack filter `award_in` (by award id or slug) in `FleetMemberFiltersConcern` and `FleetMemberQuery`. Expired qualifications don't match.
3. Frontend: badges in `MembersList` and `MemberDetailModal`, an award filter in `MembersFilterForm`, and award/revoke from the member detail for `manageAwards`.

### Phase 4 — Event gating
1. A `fleet_event_slot_required_awards` join (slot, award, optional minimum rank via `fleet_award_id` of a rank step). Ship spots apply their requirement through their slots.
2. A `FleetEventSignup` validation: the member must hold every required award, with a rank at least the required step. Expired awards don't count. A backend translations entry in all 7 locales.
3. Editor UI to set the required awards in `EventSlotList` / `EventShipModal`. The signup UI shows the requirement and why a slot is locked.

### Phase 5 — Public visibility
1. A `fleets.public_awards` boolean, default false, wired through `FleetPolicy` params, `_base.jbuilder`, the fleet and admin schemas and the settings page.
2. `Public::FleetPolicy#show_awards?`, a public awards endpoint, and awards on the public fleet member list and the public user profile when the fleet allows it.

### Phase 6 — Fleet settings UI
1. A `settings/awards.vue` page that manages tracks and awards (kind, icon, colour, ordering), gated by `manageAwards`, and linked from the settings nav.
2. Strings in all 7 frontend locales, translated by hand.

## Intent Verification

- [ ] **Define awards** — an officer creates a qualification, a commendation and a two-step rank track with icons.
- [ ] **Parallel ranks** — a member holds ranks on two tracks at once. Promoting them replaces the step on that track only.
- [ ] **Member list** — badges show on rows, and filtering by "Helmsman" lists only the holders.
- [ ] **Event gating** — a slot requiring "Drop Ship Pilot" rejects a member without it (in the API, not just the UI) and accepts one with it.
- [ ] **Visibility** — awards stay hidden on public pages until the fleet setting is turned on.

## Key files

| File | Role |
|------|------|
| `app/models/fleet_announcement.rb`, `db/data/20261009150100_grant_announcement_privileges_to_existing_roles.rb` | Privilege group + backfill pattern |
| `app/models/fleet_role.rb`, `app/models/fleet_membership.rb` | Privilege groups, capabilities, ransack, roster preloads |
| `app/models/fleet_squadron.rb` | Icon attachment pattern |
| `app/controllers/api/v1/fleet_announcements_controller.rb`, `app/policies/fleet_announcement_policy.rb` | CRUD controller + policy pattern |
| `config/routes/api/fleets_routes.rb` | Routes (fleet + public) |
| `app/controllers/concerns/fleet_member_filters_concern.rb`, `app/views/api/v1/fleet_members/_fleet_member.jbuilder` | Member list filter + row |
| `app/models/fleet_event_signup.rb`, `app/controllers/api/v1/fleet_event_signups_controller.rb` | Signup validation |
| `app/policies/public/fleet_policy.rb`, `app/controllers/api/v1/public/fleet_squadrons_controller.rb` | Public visibility |
| `app/frontend/frontend/pages/fleets/[slug]/settings/squadrons.vue`, `components/Fleets/Squadrons/*` | Settings UI pattern |
| `app/frontend/frontend/components/Fleets/MembersList`, `MembersFilterForm`, `MemberDetailModal` | Member list UI |
| `app/frontend/frontend/components/Fleets/Events/EventSlotList`, `EventShipModal` | Event editor UI |

## Not in scope (deferred)
- **Discord role sync** — decided against for v1. `discord_role_id` is reserved on the award.
- **Member award requests** — decided: award-only.

## Discovery Log

- **2026-12-01** Initial research and plan creation. The ship-model match on event ships is only checked in the client (`useShipMatch.ts`), so award gating needs its own server-side validation.

- **2026-12-01** The award endpoints sit behind a `fleet_awards` feature flag, like Task Forces. A new privilege also changes the AsyncAPI cable schema (`bin/generate-asyncapi`), not just OpenAPI. Award names are unique per fleet *and track*, so two tracks can each have a "Lieutenant". Symbols are Font Awesome names or the app's ship glyphs (`idris`, `gladius`, `valkyrie`, in `shared/glyphs/awards.ts`).

## Progress
- [x] Phase 1 — Award definitions
- [x] Phase 1b — Award catalogue
- [ ] Phase 2 — Awarding members
- [ ] Phase 3 — Member list
- [ ] Phase 4 — Event gating
- [ ] Phase 5 — Public visibility
- [ ] Phase 6 — Fleet settings UI
