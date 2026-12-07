# Mining: ore catalogue, where ores spawn, and mining reach for ships, vehicles and hand tools

Working plan for #6659. Decisions live in the issue body. Deleted before the PR merges.

## Goal

An `/ores` catalogue that shows, for each ore, its properties, the deposits that contain it and where those spawn. After that, a Mining Reach section on mining ships, vehicles and hand tools, which ships only once the break formula is calibrated.

## Open questions

- Re-parse live and ptu and push the parsed tree, so the loaders find `ores/` and `deposits/`.
- Asteroid fields with neither a place nor a name in the game's text are stored but not shown. Should they get curated names?

## What changed

### Phase 1: parse
1. `ScData::Parser::MiningParser`: parses mineable elements, rock compositions (tagged ship-asteroid / ship-surface / vehicle / fps from their folder) and the per-category global params.
2. Trace provider presets → harvestable presets → harvestable entity → `MineableParams.composition`, so that each body and field gets its deposits with their relative probabilities.
3. Re-parse live and PTU; the loader tests read the pushed tree.

### Phase 2: load + API
1. Models: `Ore` (with a link to the `Commodity` it yields), `Deposit` (a composition with its category), `DepositOre` (percentage range, probability, quality scale) and `DepositSpawn` (location + probability), versioned per build like the commodities are.
2. `ScData::Loader::MiningLoader`, registered with the other loaders.
3. `GET /ores`, `GET /ores/{slug}` and `GET /locations/{slug}/deposits`, with schemas and the regenerated clients.
4. `Ore`, `OreBuild`, `Deposit`, `DepositBuild`, `DepositOre` (an ore's slices summed into one range) and `DepositSpawn` (location or name, plus a share of the mining group).

### Phase 3: frontend
1. `pages/ores/index.vue` and `pages/ores/[slug].vue` with routes, following the pattern of `pages/commodities`.
2. The location page gets a Mining card with the rocks the place spawns, linked to ores. It sits beside the description's resources rather than replacing them.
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
- **2026-12-07** 4.10.3-live parses to 56 rocks (26 asteroid ship, 23 surface ship, 4 hand, 3 vehicle) and 33 ores. Every rock's maximums sum to exactly 100 %, and every part has probability 1. Spawned ship rocks are keyed by rarity (`common…`, `uncommon…`, `rare…`, `epic…`, `legendary…shipmineables[asteroid]_<ore>`); the per-type asteroid compositions (`asteroid_ctype_*`) are not spawned by any preset. The 595 dangling harvestable references are all in the salvage groups.

## Progress

- [x] Phase 1: parse
- [x] Phase 2: load + API
- [x] Phase 3: frontend
- [ ] Re-parse and push the parsed tree
- [ ] Phase 4: Mining Reach
