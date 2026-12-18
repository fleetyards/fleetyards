# Overlay OAuth: what Fleetyards still needs before the overlay can log in

Working plan for #6813. Decisions live in the issue body. Deleted before the PR merges.

## Goal
The overlay can log in with its scopes (including `hangar:write`), a missing scope answers 403, and the token lifecycle the overlay relies on is pinned by tests.

## What changed

### Phase 1 — Overlay scopes reach production without a re-review
1. `OVERLAY_SCOPES` gains `hangar:write`.
2. `ensure_overlay!` updates the existing row (name, public client, redirect, scopes) instead of only creating it.
3. `return_to_review` skips first-party apps: their scopes and redirect are reviewed in code.
4. New data migration calls `ensure_overlay!`.

### Phase 2 — 403 insufficient_scope
1. `Api::BaseController` answers `Doorkeeper::Errors::TokenForbidden` with 403 and `WWW-Authenticate: Bearer error="insufficient_scope"`; unknown, expired and revoked tokens stay 401.

### Phase 3 — Confirm the token lifecycle with tests
1. Refresh with the public client (no secret) rotates the refresh token and the old one stops working.
2. Access tokens last 2 h; refresh tokens carry no expiry.
3. Revoke with only `token` + `client_id` revokes for the public overlay client.
4. A throttled game sync answers 429 with `Retry-After` (already implemented; check coverage).

## Intent Verification

- [ ] **Overlay can request `hangar:write`** — authorize with the overlay scopes succeeds
- [ ] **Scope change keeps the app approved** — `ensure_overlay!` on an existing approved row leaves it approved with the new scopes
- [ ] **Missing scope is 403** — game sync with a token lacking `game:write` returns 403 + `insufficient_scope`
- [ ] **Refresh rotation, expiry, revoke without secret** — covered by tests

## Key files

| File | Role |
|------|------|
| `app/models/oauth/application.rb` | Overlay constants, `ensure_overlay!`, `return_to_review` |
| `db/data/` | Data migration syncing the overlay row |
| `app/controllers/api/base_controller.rb` | Doorkeeper error rendering |
| `config/initializers/doorkeeper.rb` | Token lifetimes, refresh tokens |
| `test/integration/oauth/overlay_client_test.rb` | Overlay flow tests |

## Not in scope (deferred)
- **Production consent-screen check** — needs a logged-in browser session; done by hand after deploy.

## Discovery Log

- **2026-12-18** Production probe: overlay app approved, scopes without `hangar:write`, data migration ran, 0 tokens. `TokenForbidden` is rescued together with the 401 errors in `Api::BaseController`. Rack::Attack responder already sets `Retry-After`.

## Progress
- [ ] Phase 1
- [ ] Phase 2
- [ ] Phase 3
