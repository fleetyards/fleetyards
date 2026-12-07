# Mining: ore catalogue, where ores spawn, and mining reach for ships, vehicles and hand tools

Working plan for #6659. Decisions live in the issue body. Deleted before the PR merges.

## Goal

An `/ores` catalogue that shows, for each ore, its properties, the deposits that contain it and where those spawn. After that, a Mining Reach section on mining ships, vehicles and hand tools, which ships only once the break formula is calibrated.

## Open questions

- Ore slugs and names: use the `resourceType` commodity's display name (e.g. "Gold") or the element key (`Gold_Ore`)? Both raw and refined commodities exist, so the page has to pick one name.
- How to present the deposit percentages: a min–max range is a single figure, the range the game rolls, so it doesn't break the one-value rule. Confirm before building the UI.
- Do the FPS and ROC deposits come from their own composition presets? Check `rockcompositionpresets` outside the `asteroidshipmining` and `surfaceshipmining` folders.
- How to label the spawn probability: as a relative weight within the body's group, or as a percentage of that group?

## What changed

### Phase 1: parse
1. `ScData::Parser::MiningParser`: parses mineable elements, rock compositions (tagged ship-asteroid / ship-surface / vehicle / fps from their folder) and the per-category global params.
2. Trace provider presets → harvestable presets → harvestable entity → `MineableParams.composition`, so that each body and field gets its deposits with their relative probabilities.
3. Re-parse live and PTU; the loader tests read the pushed tree.

### Phase 2: load + API
1. Models: `Ore` (with a link to the `Commodity` it yields), `Deposit` (a composition with its category), `DepositOre` (percentage range, probability, quality scale) and `DepositSpawn` (location + probability), versioned per build like the commodities are.
2. `ScData::Loader::MiningLoader`, registered with the other loaders.
3. `GET /ores`, `GET /ores/{slug}` and `GET /locations/{slug}/deposits`, with schemas and the regenerated clients.

### Phase 3: frontend
1. `pages/ores/index.vue` and `pages/ores/[slug].vue` with routes, following the pattern of `pages/commodities`.
2. The location page lists mineables from the deposit data, linked to ores. This replaces the description-text `resources` for the `ship_mineables` kind.
3. Link the ore page from its commodity page.
4. Translate every locale by hand.

### Phase 4: Mining Reach (separate PR, held)
1. Reconstruct the break formula; check it against in-game cracks for ship, ROC and FPS.
2. `MiningReach` (like `SalvageReach`) and a section on the ship / vehicle / equipment page.

## Intent Verification

- [ ] `/ores` lists every mineable element in the served build and filters by category.
- [ ] `/ores/quantainium` shows its properties, its deposits with percentage ranges, and its spawn locations ranked.
- [ ] A location page's mineables come from deposit data and link to ore pages.
- [ ] Every figure shown comes from the files; nothing is estimated.

## Key files

| File | Role |
|------|------|
| `data/sc_data/raw/*/Data/Libs/Foundry/Records/mining/` | Elements, compositions and global params |
| `data/sc_data/raw/*/Data/Libs/Foundry/Records/harvestable/` | Provider, harvestable and clustering presets |
| `app/lib/sc_data/parser/commodities_parser.rb` | Resource types; the link from ore to commodity |
| `app/lib/sc_data/parser/starmap_parser.rb` | Locations and the `resources` from descriptions |
| `app/lib/sc_data/loader/commodities_loader.rb` | Loader and build-versioning pattern |
| `app/lib/salvage_reach.rb` | Pattern for Mining Reach (on the #6639 branch) |
| `app/frontend/frontend/pages/commodities/` | Catalogue page pattern |
| `app/frontend/frontend/pages/locations/[slug].vue` | Where location mineables are shown |

## Not in scope (deferred)

- **Yields (SCU per rock):** need the rock volume, which the files don't carry.

## Discovery Log

- **2026-12-07** Initial research. Rock entities carry `Mass="1"`, and `miningglobalparamsship` has `defaultMass="100"`, so mass is sized at runtime.

## Progress

- [ ] Phase 1: parse
- [ ] Phase 2: load + API
- [ ] Phase 3: frontend
- [ ] Phase 4: Mining Reach
