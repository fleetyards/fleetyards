# Fleet handbook pages restricted by rank

Working plan for #6637. Decisions live in the issue body. Deleted before the PR merges.

## Goal
A fleet keeps markdown handbook pages, each readable by every member or only by members at or above a fleet role or an award-track step.

## What changed

### Phase 1 — Backend
1. `fleet_handbook_pages` table: fleet, author, title, body, lexorank `rank`, `min_fleet_role_id`, `min_fleet_award_id` (at most one set).
2. `FleetHandbookPage` model: validations (same fleet, award must be a rank step), `visible_to?(membership)`, `fleet_handbook` feature flag.
3. Deleting a role or rank step that restricts a page is refused, so a page never becomes public by accident. The fleet destroys its pages before its roles.
4. `fleet:handbook:manage` privilege (officers by default) + data migration for existing officer roles + `manageHandbook` capability.
5. Policy + controller: index (filtered), show (404 when hidden), create, update, destroy, move. Route `/fleets/:slug/handbook`.
6. openapi-ruby integration tests, components, regenerate schema.

### Phase 2 — Frontend
1. `pages/fleets/[slug]/handbook` list + page view rendered with `<Markdown>`.
2. Create/edit modal with `FormMarkdownEditor` and a restriction picker (none / role / track step).
3. Nav entries (desktop + mobile) behind the flag; labels for the privilege on the roles page.
4. Translations in all 7 locales, frontend and backend.

## Intent Verification

- [ ] Rank 1 member doesn't see the rank 2 page in the list, and GET by id is 404
- [ ] Rank 2 member sees both rank 1 and rank 2 pages
- [ ] Role-gated page: Officer sees it, Member doesn't
- [ ] Manager sees every page and its restriction
- [ ] Deleting a restricting role/step fails with a validation error

## Key files

| File | Role |
|------|------|
| `app/models/fleet_handbook_page.rb` | Model + visibility rule |
| `app/policies/fleet_handbook_page_policy.rb` | Read/manage rules |
| `app/controllers/api/v1/fleet_handbook_pages_controller.rb` | API |
| `test/integration/api/v1/fleet_handbook_pages_test.rb` | OpenAPI + request tests |
| `app/frontend/frontend/pages/fleets/[slug]/handbook*` | UI |

## Discovery Log

- **2026-12-06** Initial research and plan creation

## Progress
- [ ] Phase 1
- [ ] Phase 2
