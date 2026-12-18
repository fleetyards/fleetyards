# Live squad status for the overlay: join-code squads over ActionCable

Working plan for #6814. Decisions live in the issue body. Deleted before the PR merges.

## Goal
Players join a squad by code and see each other's live vitals over ActionCable, from the overlay with a `game:live` token or from a browser session, with nothing stored in Postgres.

## What changed

### Phase 1 — Squad store (Redis)
1. `Squad` in `app/lib`: create with a unique 6-character code, join (leaving the previous squad), leave, membership, statuses with a 15 s TTL, a 4-per-second publish limit, cleanup when empty.

### Phase 2 — REST
1. `POST /v1/squads`, `GET /v1/squads/{code}`, `POST /v1/squads/{code}/members`, `DELETE /v1/squads/{code}/members/me`.
2. Session or `game:live` token. Rack::Attack throttles for create and join.

### Phase 3 — Cable
1. `ApplicationCable::Connection` authenticates a bearer token (header only), keeps it as `oauth_token`, and counts it towards presence.
2. `ApplicationCable::Channel` rejects token connections unless the channel declares `accepts_oauth_scope`.
3. `SquadStatusChannel`: members only, sanitised and throttled `publish`, `status`/`joined`/`left` broadcasts, token re-check on a timer, presence heartbeat.

### Phase 4 — Scope and docs
1. `game:live` in Doorkeeper `optional_scopes`, `OVERLAY_SCOPES`, all locales, both scope lists in the frontend.
2. OpenAPI and AsyncAPI generated from the tests.

## Key files

| File | Role |
|------|------|
| `app/lib/squad.rb` | Redis store |
| `app/controllers/api/v1/squads_controller.rb`, `squad_members_controller.rb` | REST |
| `app/channels/application_cable/connection.rb`, `channel.rb` | Token auth, default deny |
| `app/channels/squad_status_channel.rb` | Live channel |
| `config/initializers/rack_attack.rb` | Throttles |

## Discovery Log

- **2026-12-18** Stacked on the overlay OAuth branch: it adds the data migration that keeps the overlay approved when its scopes change.

## Progress
- [ ] Phase 1
- [ ] Phase 2
- [ ] Phase 3
- [ ] Phase 4
