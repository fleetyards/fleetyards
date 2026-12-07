# Saved filter sets: name and reuse list filters

Working plan for #6661. Decisions live in the issue body. Deleted before the PR merges.

## Goal

A logged-in user can save a list's current filters under a name, switch between saved sets from one menu on every `FilteredList`, rename and delete them, and get them back on any device.

## Open questions

None — admin scope, stale keys, OAuth scope and limits are settled in the issue body.

## What changed

### Phase 1 — Backend resource
1. Migration `create_saved_filters`: uuid id, `user_id` (uuid, FK), `path` string, `name` string, `query` jsonb default `{}`; unique index `[user_id, path, name]`.
2. `SavedFilter` model: `belongs_to :user`, validations, per-user limit; `has_many :saved_filters, dependent: :destroy` on `User`.
3. `SavedFilterPolicy` (copy of `FleetchartLayoutPolicy`).
4. `Api::V1::SavedFiltersController` index (optionally `?path=`), create, update, destroy; name clash race rescued like `saved_without_a_name_clash`.
5. Routes file + `draw` in `config/routes/api/v1_routes.rb`.
6. Jbuilder views, OpenAPI output/input/query components.
7. Request test `test/integration/api/v1/saved_filters_test.rb`, factory, model test; `bin/generate-schema`.
8. Backend translations (activerecord errors, limit message) in all 7 locales.

### Phase 2 — Shared menu
1. `SavedFilters` component in `app/frontend/shared/components/FilteredList/` toolbar (`BtnDropdown`): list sets for `route.path`, apply, "Save current filters", rename, delete (`BtnConfirm`).
2. Name modal modelled on `Cart/ListModal`.
3. Apply = `router.push({ path, query })` with sanitised query: unknown keys dropped, `*In` values as lists; a message names how many filters no longer exist.
4. Hidden when logged out; not mounted in the admin app.
5. Frontend translations in `filteredList.json` for all 7 locales.

### Phase 3 — Accepted keys per list
1. `FilteredList` prop for accepted filter keys; each FilterForm's list passes them.
2. Vitest for sanitising, apply, and the menu.

## Intent Verification

- [ ] Saving, applying, renaming and deleting a set works on hangar, models and components lists
- [ ] A set survives logout/login and shows in a second browser
- [ ] A set with a removed key applies without a 400 and reports the dropped filter
- [ ] Applying a set does not get overridden by the last-filter auto-restore
- [ ] Logged-out visitors see no menu
- [ ] All 7 locales translated, frontend and backend

## Key files

| File | Role |
|------|------|
| `app/models/fleetchart_layout.rb` | Template: named, per-user, limited record |
| `app/controllers/api/v1/fleetchart_layouts_controller.rb` | Template controller, scopes, name-clash rescue |
| `app/policies/fleetchart_layout_policy.rb` | Template policy |
| `test/integration/api/v1/fleetchart_layouts_test.rb` | Template request spec (generates the schema) |
| `app/frontend/shared/components/FilteredList/index.vue` | Toolbar where the menu goes; `getQuery`, `resetQuery` |
| `app/frontend/shared/composables/useFilters.ts` | Excluded keys, `asLists` |
| `app/frontend/shared/stores/filters.ts` | Last-filter restore that must not fight applying |
| `app/frontend/frontend/components/Fleetchart/Canvas/SavedLayouts/index.vue` | Frontend CRUD hooks pattern |
| `app/frontend/frontend/components/Cart/ListModal/index.vue` | Name modal pattern |

## Not in scope (deferred)
- **Fleet-shared sets** — builds on the per-user version.
- **Per-list default set** replacing the auto-restore.

## Discovery Log

- **2026-12-07** Initial research and plan creation
- **2026-12-07** `Middleware::TransformParameters` deep-decamelizes request body keys, so a query stored as a JSON object would come back as `manufacturer_in`. A set stores the list's URL query as a string instead (`stringifyQuery` / `parseQuery`).
- **2026-12-07** Filter forms report their keys through an injection from `FilteredList` (`useListFilterKeys`); a list whose form reports nothing shows no menu, which also keeps it out of the admin app. Members switch fields per view, so registration is reactive.
- **2026-12-07** Migration not run locally (`db:migrate` blocked in auto mode); `db/schema.rb` hand-edited.

## Progress
- [x] Phase 1
- [x] Phase 2
- [x] Phase 3
