# API: game sync endpoint for the overlay/companion app

Working plan for #6631. Decisions live in the issue body. Deleted before the PR merges.

## Goal
The overlay can sign in through OAuth (public client, PKCE, loopback redirect), upload batches of flight sessions, ship locations, wallet and tracked contract to `POST /v1/hangar/game-sync`, and remove everything it synced with `DELETE /v1/hangar/game-sync`.

## Open questions
- None.

## What changed

### Phase 1: OAuth for the overlay
1. `config/initializers/doorkeeper.rb`: add `game:write`, `game:wallet` and `game:contract` to `optional_scopes`. Extend `force_ssl_in_redirect_uri` so loopback IPs (`127.0.0.1`, `[::1]`) are exempt as well as `localhost` (RFC 8252; Doorkeeper already ignores the port for loopback IPs). Turn on `force_pkce`.
2. Add scope descriptions in `config/locales/*/doorkeeper.yml`, translated by hand for every locale, and add the scopes to `AVAILABLE_SCOPES` in `app/frontend/frontend/pages/settings/oauth-applications/scopes.ts`.
3. Register the overlay app with a data migration: an approved public client with a fixed `uid`, redirect `http://127.0.0.1/callback`, scopes `public profile:read hangar:read game:write game:wallet game:contract`. The dev seed uses the same uid.
4. Tests: authorize plus token exchange with PKCE for a public client on a loopback redirect with any port; a public client without a code challenge is refused; a loopback http redirect is accepted in production config.

### Phase 2: Schema
1. `vehicle_log_entries`: add `external_id` (uuid, unique with `vehicle_id`), `source` (enum: `manual`, `game_sync`; default `manual`), `channel` (enum: `live`, `ptu`, `eptu`; nullable) and `data` (jsonb, the raw session payload).
2. New table `user_game_states`, one row per user: `uec_balance`, `uec_balance_at`, `contract` (jsonb), `contract_at`. Owner-only.
3. `vehicles.location_synced_at`, so a delete only clears locations that the sync set.

### Phase 3: Matching services
1. `GameSync::ModelMatcher`: `className` → model through `sc_data_identifier` (lowercased), then `ScData::UnlistedModels#base_model_for` for variants and paints, then `ScDataUnlistedModel` decisions (`model` / `paint` → `base_model`). Only 64 of 247 models have an `sc_key`, so matching by `sc_key` alone isn't enough.
2. `GameSync::LocationResolver`: walks the hierarchy from most to least specific and resolves by `sc_refs` (GUID) → `sc_key` → normalized name scoped by ancestors. It follows `Uex::TerminalLocationMatcher` and `GameMissionsLoader#offered_locations`. IDs it can't resolve are collected as `unmatchedLocations`.
3. `GameSync::Importer`: per session it returns `logged` / `ambiguous` / `notInHangar` / `unmatched`. It upserts the log entry by `(vehicle_id, external_id)`, sets `vehicle.location` + `location_synced_at` from `leftAt`, and writes the wallet/contract only when the token has the matching scope.

### Phase 4: Endpoints
1. `config/routes/api/hangar_routes.rb`: `post "game-sync"` and `delete "game-sync"` → `HangarGameSyncsController`.
2. Controller: `doorkeeper_authorize! "game:write"` (no session-cookie path; it is a client-only API), `hangar:read` for matching is implied by the vehicle lookup on `current_resource_owner`. It needs a policy and `authorize!`.
3. `delete`: removes `source: game_sync` log entries, the user's `user_game_states` row, and clears `location`/`location_id` on vehicles with `location_synced_at`.
4. OpenAPI components: `inputs/game_sync_input.rb` with nested session/location/wallet/contract components and `maxItems` limits; `hangar/game_sync_result.rb`, `game_sync_session_result.rb`; enums `game_sync_session_outcome_enum.rb` and `game_channel_enum.rb` sourced from model constants. Run `./bin/generate-schema`.
5. Rack::Attack throttle `"game-sync"` per `account_bucket`.

### Phase 5: Server-generated titles and PTU visibility
1. The log entry title for `game_sync` entries is rendered from `data` with I18n at read time (e.g. "Flight: Lorville → Port Tressler, 1 h 38 m"), translated for every locale. The stored `title` is the English fallback that satisfies the column.
2. The log index hides `channel: ptu/eptu` by default and takes a filter to include them. Public log entries stay as they are (synced entries are private by default).

### Phase 6: Frontend
1. Log page and LogCard: show the channel badge and a "from game" marker on synced entries, plus a toggle for PTU entries.
2. Owner-only wallet and tracked contract on the hangar page, from `user_game_states` (via `me` or its own endpoint, following the "panels own their data" rule).

## Intent Verification

- [ ] **OAuth:** a public client completes Authorization Code + PKCE on `http://127.0.0.1:<any port>/callback` with refresh tokens, and the consent screen lists the three `game:*` scopes by name in every locale.
- [ ] **Idempotent sessions:** posting the same session UUID twice creates one log entry.
- [ ] **Outcomes:** each session returns `logged` (vehicle + entry ID), `ambiguous` (candidate vehicle IDs; the overlay resends with `vehicleId`), `notInHangar` (model) or `unmatched`; variants and paints resolve to the base model.
- [ ] **Locations:** `leftAt` sets the vehicle's owner-only location to the most specific known level; unknown IDs come back as `unmatchedLocations`.
- [ ] **Scopes:** wallet and contract are only written with `game:wallet` / `game:contract`, and are never visible to fleets or public endpoints.
- [ ] **PTU:** PTU sessions are stored with their channel and hidden in the log by default.
- [ ] **Delete:** `DELETE /v1/hangar/game-sync` removes everything the sync wrote and nothing else.
- [ ] **Rate limit:** the per-token throttle returns 429.

## Key files

| File | Role |
|------|------|
| `config/initializers/doorkeeper.rb` | scopes, loopback redirect, PKCE |
| `config/locales/*/doorkeeper.yml` | consent screen scope names |
| `app/frontend/frontend/pages/settings/oauth-applications/scopes.ts` | scope list for app settings and admin |
| `app/models/vehicle_log_entry.rb` | log entries |
| `app/lib/sc_data/unlisted_models.rb` | `base_model_for`, `models_by_identifier` |
| `app/models/sc_data_unlisted_model.rb` | game key alias decisions |
| `app/lib/uex/terminal_location_matcher.rb` | pattern for location hierarchy matching |
| `app/models/concerns/linked_locations.rb` | `vehicle.location` link |
| `app/controllers/api/v1/hangar_blueprint_imports_controller.rb` | batch/match endpoint pattern |
| `config/routes/api/hangar_routes.rb` | routes |
| `config/initializers/rack_attack.rb` | throttles |
| `test/support/oauth_test_helpers.rb` | `oauth_headers_for` |

## Not in scope (deferred)
- **Loadout suggestions from observed weapon names:** the issue comment puts them in a later version, after matching has been checked against real telemetry data.

## Discovery Log

- **2026-12-04** Initial research and plan creation. Doorkeeper already supports PKCE, public clients and port-agnostic loopback matching, but `force_ssl_in_redirect_uri` rejects `http://127.0.0.1` outside dev/test. No OAuth apps are seeded today; apps are user-registered and admin-approved.

- **2026-12-04** Phase 1: the overlay app is first-party with no owner (`validate_owner?` skips it); the admin views already handle a nil owner. A public client without a code challenge is refused with a 400 redirect carrying `error=invalid_request`. `./bin/generate-schema` is still due: the Oauth2 security scheme lists every Doorkeeper scope, and CI's schema check regenerates it.
- **2026-12-04** Phases 2-6: only live sessions move a ship's location (a test build keeps its own hangar), and an older session or wallet/contract value never overwrites a newer one. Session ids are checked as UUIDs before the idempotency lookup, since a non-UUID casts to nil and would match manual entries. Outcome values follow the snake_case enum convention (`not_in_hangar`). A missing scope answers 401, as everywhere in the API. Added `GET /hangar/game-state` (owner-only; OAuth sees only what `game:wallet` / `game:contract` cover) for the hangar page. Loaner rows are never logged into; `heldAsLoaner` tells the overlay not to suggest adding such a ship.

## Progress
- [x] Phase 1: OAuth for the overlay
- [x] Phase 2: Schema
- [x] Phase 3: Matching services
- [x] Phase 4: Endpoints
- [x] Phase 5: Titles and PTU visibility
- [x] Phase 6: Frontend
