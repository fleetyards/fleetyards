# Import each paint's rendered views from the ship export

Working plan for #6801. Decisions live in the issue body. Deleted before the PR merges.

## Goal
A paint carries the same rendered views as its ship, imported from `ship-views/<ship>/paints/<palette-slug>/`, served by the public and admin APIs and editable in the admin.

## Open questions
- Does the export render the uncoloured views per paint too, or only `_colored`? An uncoloured render would match the ship's own. The import takes whatever is listed, but the schema and UI could skip fields that will never be filled.
- Where does the public frontend show a paint's views? Candidates: the ship page's views and blueprint when `?paint=` is picked, PaintBooth cards, a vehicle whose picture is a paint. The issue's criteria stop at the API and admin.
- When one palette stands for several paints (variants, liveried variants), should one blob be shared, the way the paint maps share one? `RenderImport` fetches and uploads per record.

## What changed

### Phase 1 — Keep paint renders off the ship
1. `ShipViewsImportJob`: leave `paints/` keys out of the listing passed to the ship's own `import`. `ShipViewFields.field_for` reads only the basename by design (shared fixture with the admin's `mapping.ts`), so the filter belongs in the job.
2. Test: a listing with `paints/<slug>/flight_angled_colored.webp` and no ship `flight_angled_colored` attaches nothing to the model.

### Phase 2 — Paint attachments
1. One shared list of the rendered view names (every viewpoint × flight/extended/landed × plain/colored), used by `Model` and `ModelPaint`, rather than a second hand-written copy.
2. `ModelPaint`: declare the attachments; `trim_attachment` for the hand-uploadable ones.
3. Migration: `model_paints.view_md5s` (jsonb, default `{}`, not null) and `model_paints.views_digest` (string), the columns `RenderImport` writes.
4. `FleetchartTopViewAnalyzer::MEASURED_ATTACHMENTS`: add `ModelPaint`, so a paint's top view gets its `angled_extent`.

### Phase 3 — Import
1. `ScData::PaintViewsImport` (pattern: `CharacterFacesImport`): includes `RenderImport`, takes one palette's `paints/<slug>/…` entries as `listing: {"files" => subset}` per paint, logs what it attached.
2. Slug → paints: extract the resolver from `TexturedPaintsImport` (`paints_for`, `paint_components`, liveried variants) so both imports share it; a slug missing from `flight_textured.json` matches nothing and is logged.
3. `ShipViewsImportJob`: run it after the paint maps, also on paints-only runs; a failure clears `ship_views_digest` so the ship is tried again.
4. Tests in `test/jobs/sc_data/ship_views_import_job_test.rb`: attach, unchanged md5 not fetched, hand upload kept, detached restored on a one-ship run, unmatched slug logged, paints-only run.

### Phase 4 — API
1. Public `api/v1/model_paints/_base.jbuilder`: the views, with a list/detail split like `Model::DETAIL_VIEW_ATTACHMENT_NAMES` so lists don't preload 48 blobs per paint; bump the `_model_paint` cache key.
2. Preloads: `api/v1/vehicle_paints_controller.rb`, `api/v1/models_controller.rb#paints`, `api/v1/model_paints_controller.rb`, admin index.
3. Admin `admin/api/v1/model_paints/_base.jbuilder` and permitted params (including the missing `front_view`).
4. Schemas: `model_paint_media.rb` (uncomment `frontView`), `admin_model_paint_media.rb`, `model_paint_input.rb`; `bin/generate-schema`; integration tests.

### Phase 5 — Admin
1. `admin/pages/models/[id]/edit/paints.vue`: show and upload the views per pose, reusing the model's views editor pieces where they fit.

## Intent Verification

- [ ] **Paint renders never land on the ship** — a ship listing with only paint renders of a view leaves the model's field empty
- [ ] **Each paint gets its palette's renders** — after an import, `ModelPaint#<pose>_<view>` is attached for every listed file of its slug
- [ ] **Unchanged renders are not fetched again** and a hand upload survives an unchanged listing
- [ ] **APIs serve the views** — public detail, admin, generated clients
- [ ] **Admin can see and replace them** on the paint form

## Key files

| File | Role |
|------|------|
| `app/jobs/sc_data/ship_views_import_job.rb` | Ship import; filter `paints/`, call the paint import |
| `app/lib/sc_data/render_import.rb` | md5/digest attach logic reused per paint |
| `app/lib/sc_data/textured_paints_import.rb` | Palette slug → paints resolver to share |
| `app/lib/sc_data/character_faces_import.rb` | Pattern for a `RenderImport` companion class |
| `app/lib/sc_data/ship_view_fields.rb` | File name → field rules (basename only) |
| `app/models/model_paint.rb`, `app/models/model.rb` | Attachments, shared view list |
| `lib/fleetchart_top_view_analyzer.rb` | `angled_extent` for top views |
| `app/views/api/v1/model_paints/*`, `app/views/admin/api/v1/model_paints/*` | Serialization |
| `app/api_components/**/model_paint*` | OpenAPI schemas |
| `app/frontend/admin/pages/models/[id]/edit/paints.vue` | Admin paint form |
| `test/jobs/sc_data/ship_views_import_job_test.rb` | Import tests (`publish`, `publish_paints` helpers) |

## Not in scope (deferred)
- **Public frontend display of paint views** — pending the open question above.

## Discovery Log

- **2026-12-17** Each paint the palette stands for gets its own upload of a render: `RenderImport` works per record, and keeps per-record hand uploads and detached renders. Palettes standing for several paints are rare (liveried variants), so sharing one blob was not worth a second attach path.
- **2026-12-17** ActiveStorage turns the `/` of `paints/<slug>/flight_top.webp` into `-` in the blob's file name.
- **2026-12-17** Existing hand-uploaded paint top views get their `angled_extent` from a data migration, as the ship and package ones did.
- **2026-12-17** Initial research. Paint renders are not uploaded yet; layout from the export: `ship-views/<ship>/paints/<palette-slug>/<pose>_<view>[_colored].webp`, listed in the ship's `files.json`. Today such a file would be mapped to the ship's own field by basename.

## Progress
- [x] Phase 1 — Keep paint renders off the ship
- [x] Phase 2 — Paint attachments
- [x] Phase 3 — Import
- [x] Phase 4 — API
- [x] Phase 5 — Admin
