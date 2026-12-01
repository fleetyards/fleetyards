# Admin API tokens with scoped resources, access level and expiry

Working plan for #6604. Decisions live in the issue body. Deleted before the PR merges.

## Goal

Admins can create revocable personal tokens with an optional expiry that authenticate the admin API via `Authorization: Bearer`. Each token is limited to chosen resources and to read-only or read-write.

## What changed

### Phase 1 — Model and storage

1. Migration `create_admin_api_tokens`, uuid PK:
   - `admin_user_id` FK with cascade delete
   - `name`
   - `token_digest` (unique; HMAC-SHA256 of the secret)
   - `token_prefix`, the first characters shown in the UI
   - `resource_access` (string array)
   - `access_level`: `read` or `read_write`
   - `expires_at` (null = no expiry)
   - `last_used_at`, `last_used_ip`
   - `revoked_at`
2. `AdminApiToken` model:
   - The secret is `fya_` followed by `SecureRandom.urlsafe_base64(32)`. Only the HMAC digest (keyed from credentials) is stored, and the secret is returned once on create.
   - Validations:
     - resources must come from `AdminUser::AVAILABLE_PRIVILEGES`, and from the admin's own privileges unless they are a super admin
     - `expires_at` absent (no expiry) or in the future
   - Lookup: `authenticate(secret)` finds by digest, then rejects revoked or expired tokens.
   - `touch_usage!` writes `last_used_at` and IP, at most once per 15 minutes (same pattern as `User#record_activity!`).
3. `AdminUser has_many :api_tokens`.

### Phase 2 — Authentication and narrowing

1. In `Admin::Api::BaseController`, a Bearer header resolves to a token:
   - Unknown, expired or revoked tokens get 401 through the existing JSON failure app shape.
   - Without a Bearer header, the Devise session works as today.
   - A Bearer request never touches the session.
2. `current_admin_user` returns a `TokenScopedAdmin` wrapping the admin:
   - `has_access?` is true only when both the admin (including a super admin) and the token's resources allow it
   - `super_admin?` is always false
   - everything else is delegated, so whodunnit, the feature-flag audit and policies keep working
3. A read-only token is refused (403) on non-safe methods.
4. Endpoints that are hard-blocked for tokens (403), via a class-level `deny_api_tokens` in each controller:
   - `admin_users`
   - `sessions`
   - `users#login_as`, `fleet_members#login_as`
   - `oauth_applications` writes
   - the token endpoints themselves
5. Rack-attack: throttle failed Bearer auth per IP on the admin host.

### Phase 3 — Admin API for tokens (session only)

1. Routes: `GET/POST /api-tokens`, `DELETE /api-tokens/:id` (revoke). Super admins also get `GET /admin-users/:id/api-tokens`.
2. Integration tests first, using the openapi-ruby DSL.
3. Components:
   - `AdminApiToken`
   - `AdminApiTokens`
   - `inputs/AdminApiTokenInput`
   - `enums/AdminApiTokenAccessLevelEnum`
   - `AdminApiTokenCreated`, which carries the one-time secret
4. Admin document: add `BearerAuth` as an alternative security scheme.
5. `bin/generate-schema`.

### Phase 4 — Admin UI

1. `pages/api-tokens` (index + create), linked from the footer user menu.
2. The create form reuses `AdminUsers/ResourceAccess` limited to the admin's privileges, plus an access-level toggle and a lifetime select (7 / 30 / 90 / 365 days or no expiry).
3. After create, a one-time secret view with a copy button and a "will not be shown again" warning.
4. The list shows name, prefix, resources, access level, expiry (expired ones marked), last used, and a revoke button with confirmation.
5. On the admin user page, super admins see that admin's tokens.
6. Translations in all 7 locales.

## Intent Verification

- [ ] Token created in the UI works with `curl -H "Authorization: Bearer …"` against `/api/v1/feedback`
- [ ] The same token is refused for a resource it lacks (403), after expiry or revocation (401), and on POST when read-only (403)
- [ ] Removing the privilege from the admin narrows their token at once
- [ ] `admin_users`, `sessions`, `login_as` and token endpoints refuse token auth
- [ ] Only the digest is in the database; the secret starts with `fya_`

## Key files

| File | Role |
|------|------|
| `app/controllers/admin/api/base_controller.rb` | Bearer resolution, `current_admin_user` override, read-only and deny checks |
| `app/models/admin_user.rb`, `app/models/concerns/resource_access_concern.rb` | Privileges and `has_access?` |
| `app/policies/admin/base_policy.rb`, `admin_user_policy.rb` | Policy checks the scoped admin must pass or fail |
| `config/initializers/rack_attack.rb` | Failed-auth throttle |
| `config/routes/admin/api/v1_routes.rb` | Token routes |
| `app/api_components/admin/v1/schemas/**` | Token components |
| `test/integration/admin/api/v1/**` | Spec-first tests incl. Bearer cases |
| `app/frontend/admin/pages/api-tokens/**`, `components/Navigation/index.vue` | UI and user-menu entry |
| `app/frontend/translations/*/` | 7 locales |

## Not in scope (deferred)

- **Token auth for ActionCable and direct uploads**: these read the warden session, so token clients cannot use them. Tools polling the API do not need them.

## Discovery Log

- **2026-12-01** Token narrowing went onto the real `AdminUser` instance (a non-persisted `api_token`), not a delegator: assigning a wrapper to `resolved_by`, `admin_user` and similar associations raises a type mismatch.
- **2026-12-01** Overriding Devise's `authenticate_admin_user!` instead of adding a new callback keeps `SessionsController`'s `except: [:create]` redeclaration working unchanged.
- **2026-12-01** The migration was not run locally (`db:migrate` is blocked here); `db/schema.rb` was written by hand to match it.
- **2026-12-01** Initial research and plan creation. The admin API host has no rate limiting today. Doorkeeper tokens are encrypted rather than hashed; no digest-only token model exists yet.

## Progress

- [x] Phase 1 — Model and storage
- [x] Phase 2 — Authentication and narrowing
- [x] Phase 3 — Admin API for tokens
- [x] Phase 4 — Admin UI
