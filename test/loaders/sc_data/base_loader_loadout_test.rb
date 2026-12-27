# frozen_string_literal: true

require "test_helper"

# Characterization tests for `#update_loadout` -- the recursive walk that turns a
# parsed loadout tree into hardpoint rows. It had no coverage at all, and it is
# both the most consequential code in the ingest path (a bug here silently
# reshapes every ship's loadout) and the next thing due for refactoring.
#
# These pin behaviour as it *is*, quirks included. Several assertions below
# describe things that look like bugs; they are marked as such. A refactor that
# changes one should fail here and be an explicit decision, not a surprise.
module ScData
  module Loader
    class BaseLoaderLoadoutTest < ActiveSupport::TestCase
      setup do
        @loader = ::ScData::Loader::BaseLoader.new
        @model = create(:model)
      end

      private def update_loadout(parent, loadout, **kwargs)
        @loader.send(:update_loadout, parent, loadout, **kwargs)
      end

      private def game_files_hardpoints(parent)
        parent.hardpoints.reload.where(source: :game_files)
      end

      # A loader reads its build from `ScData::Source` in the constructor, so
      # wrapping a call in `ScData::Source.with` does not move it -- and
      # `sc_environment` is an accessor precisely so a caller can point a loader
      # it already has somewhere else. This is what a load of another
      # environment actually looks like.
      private def loading_as(environment, version)
        @loader.sc_environment = environment
        @loader.sc_version = version
      end

      # --- Resolution by key ------------------------------------------------

      test "creates a game_files hardpoint per entry and resolves the component by key" do
        component = create(:component, sc_key: "power_plant_s2", size: "2")

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_power", "key" => "power_plant_s2"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal "hardpoint_power", hardpoint.sc_name
        assert_equal component, hardpoint.component
        assert_equal "game_files", hardpoint.source
      end

      # The game files are inconsistent about capitalisation on both sides, so
      # the name is stored lowered and the key is lowered for the lookup.
      test "downcases the hardpoint name and the key it looks the component up by" do
        component = create(:component, sc_key: "power_plant_s2")

        update_loadout(@model, {"loadout" => [{"name" => "Hardpoint_POWER", "key" => "Power_Plant_S2"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal "hardpoint_power", hardpoint.sc_name
        assert_equal component, hardpoint.component
      end

      # Size is carried onto both bounds: a loaded hardpoint is exactly the size
      # of what sits in it, not a range.
      test "takes min_size and max_size from the component size" do
        create(:component, sc_key: "shield_s3", size: "3")

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_shield", "key" => "shield_s3"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal 3, hardpoint.min_size
        assert_equal 3, hardpoint.max_size
      end

      # A port declares what it accepts, which is what a swap has to satisfy. The
      # Retaliator's ordnance bay is the case that needs it: S3-S9, and a bomb
      # launcher is as welcome in it as the S9 torpedo rack sitting there.
      test "persists the types a port declares it accepts" do
        create(:component, sc_key: "torpedo_rack_s9", size: "9")

        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_torpedo_launcher_fore",
          "key" => "torpedo_rack_s9",
          "min_size" => "3",
          "max_size" => "9",
          "types" => ["MissileLauncher", "BombLauncher", "WeaponGun"]
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal ["MissileLauncher", "BombLauncher", "WeaponGun"], hardpoint.types
        assert_equal 3, hardpoint.min_size
        assert_equal 9, hardpoint.max_size
      end

      test "clears the sub types a port stops restricting" do
        create(:component, sc_key: "gun_s1", size: "1")
        port = {"name" => "hardpoint_weapon", "key" => "gun_s1", "types" => ["WeaponGun"]}

        update_loadout(@model, {"loadout" => [port.merge("sub_types" => {"WeaponGun" => ["Gun"]})]})
        update_loadout(@model, {"loadout" => [port.merge("sub_types" => {})]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_empty hardpoint.sub_types
        assert_empty hardpoint.facts.sub_types
      end

      # Which of the nine bomb racks a port takes is decided by a tag, not by
      # the type and size it shares with the other eight.
      test "persists the tags a port names and whether it may be changed" do
        create(:component, sc_key: "torpedo_rack_s9", size: "9")

        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_torpedorack",
          "key" => "torpedo_rack_s9",
          "port_tags" => ["Eclipse_BombRack"],
          "required_tags" => ["Eclipse_BombRack"],
          "flags" => ["editable", "swaponly"]
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal ["Eclipse_BombRack"], hardpoint.port_tags
        assert_equal ["Eclipse_BombRack"], hardpoint.required_tags
        assert_equal ["editable", "swaponly"], hardpoint.flags
      end

      test "leaves the tags alone for a port that names none" do
        create(:component, sc_key: "cooler_s1", size: "1")

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_cooler", "key" => "cooler_s1"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal [], hardpoint.port_tags
        assert_equal [], hardpoint.flags
      end

      # The size shown for a port stays the size of what is in it: the files
      # carry ports declared 0-0 holding an S1 door, so the declaration only
      # gets to lower the floor.
      test "keeps the installed size as max_size when the declaration disagrees" do
        create(:component, sc_key: "cargo_door_s1", size: "1")

        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_cargo_pod",
          "key" => "cargo_door_s1",
          "min_size" => "0",
          "max_size" => "0"
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal 1, hardpoint.max_size
      end

      test "ignores a declared floor above the installed size" do
        create(:component, sc_key: "cooler_s3", size: "3")

        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_cooler",
          "key" => "cooler_s3",
          "min_size" => "5",
          "max_size" => "9"
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal 3, hardpoint.min_size
        assert_equal 3, hardpoint.max_size
      end

      # An empty port has no installed size to fall back on, and used to get no
      # size at all -- so an empty module slot could not say what fits it.
      test "takes both bounds from the declaration when the port is empty" do
        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_ordnance_bay",
          "min_size" => "3",
          "max_size" => "5",
          "types" => ["BombLauncher"]
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_nil hardpoint.component
        assert_equal 3, hardpoint.min_size
        assert_equal 5, hardpoint.max_size
        assert_equal ["BombLauncher"], hardpoint.types
      end

      test "resolves by ref when the entry carries no key" do
        component = create(:component, sc_ref: "a1b2c3", sc_key: "cooler_s1")

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_cooler", "ref" => "a1b2c3"}]})

        assert_equal component, game_files_hardpoints(@model).sole.component
      end

      # QUIRK: key and ref are an if/elsif, so a key that is present but does not
      # resolve leaves the hardpoint empty even when the ref alongside it would
      # have resolved. Ref is a fallback for a *missing* key, not a failed one.
      test "does not fall back to ref when a present key fails to resolve" do
        create(:component, sc_ref: "a1b2c3", sc_key: "cooler_s1")

        update_loadout(
          @model,
          {"loadout" => [{"name" => "hardpoint_cooler", "key" => "no_such_key", "ref" => "a1b2c3"}]}
        )

        assert_nil game_files_hardpoints(@model).sole.component
      end

      # An unresolved entry still gets a row: the ship has a slot there even if
      # we cannot say what fills it.
      test "keeps the hardpoint with no component when nothing resolves" do
        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_mystery", "key" => "absent"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal "hardpoint_mystery", hardpoint.sc_name
        assert_nil hardpoint.component
      end

      # --- default_loadout fallback ----------------------------------------

      test "adopts key and ref from the matching default_loadout entry when the item has neither" do
        component = create(:component, sc_key: "default_gun")

        update_loadout(@model, {
          "loadout" => [{"name" => "hardpoint_gun"}],
          "default_loadout" => [{"name" => "hardpoint_gun", "key" => "default_gun"}]
        })

        assert_equal component, game_files_hardpoints(@model).sole.component
      end

      # QUIRK: the item is matched to its default by exact `name`, while the
      # hardpoint row is keyed on the *downcased* name. So a default whose
      # capitalisation differs is silently not applied.
      test "matches default_loadout on the raw name, case-sensitively" do
        create(:component, sc_key: "default_gun")

        update_loadout(@model, {
          "loadout" => [{"name" => "Hardpoint_Gun"}],
          "default_loadout" => [{"name" => "hardpoint_gun", "key" => "default_gun"}]
        })

        assert_nil game_files_hardpoints(@model).sole.component
      end

      # --- Derived module keys ---------------------------------------------

      test "derives <model>_module for a *_module entry with no key or ref" do
        @model.update!(sc_key: "drak_caterpillar")
        component = create(:component, sc_key: "drak_caterpillar_module")

        update_loadout(@model, {"loadout" => [{"name" => "cargo_module"}]})

        assert_equal component, game_files_hardpoints(@model).sole.component
      end

      test "leaves the entry unresolved when no component matches the derived module key" do
        @model.update!(sc_key: "drak_caterpillar")

        update_loadout(@model, {"loadout" => [{"name" => "cargo_module"}]})

        assert_nil game_files_hardpoints(@model).sole.component
      end

      # The derivation is gated on the parent being a Model, so the same entry
      # nested under a hardpoint does not get it.
      test "does not derive a module key when the parent is a hardpoint" do
        @model.update!(sc_key: "drak_caterpillar")
        create(:component, sc_key: "drak_caterpillar_module")
        parent = create(:hardpoint, parent: @model, source: :game_files, sc_name: "bay")

        update_loadout(parent, {"loadout" => [{"name" => "cargo_module"}]})

        assert_nil game_files_hardpoints(parent).sole.component
      end

      # --- Hidden components are flattened away -----------------------------

      # A hidden component is a container the game files model as an item -- a
      # door that holds a cargo grid. It gets no hardpoint of its own; its
      # sub-hardpoints are promoted onto the parent under a compound name.
      test "flattens a hidden component into parent-named child hardpoints" do
        cargo_grid = create(:component, sc_key: "cargo_grid_s4", size: "4")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: cargo_grid, source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal "hardpoint_door-grid", hardpoint.sc_name
        assert_equal cargo_grid, hardpoint.component
      end

      # The items loader cannot always resolve a hidden component's own
      # sub-hardpoints, so the model's nested loadout is consulted to fill the
      # gap -- matched on the sub-hardpoint's (already lowered) name.
      test "fills a blank sub-component from the nested loadout" do
        cargo_grid = create(:component, sc_key: "cargo_grid_s4")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: nil, source: :game_files)

        update_loadout(@model, {
          "loadout" => [{
            "name" => "hardpoint_door",
            "key" => "cargo_door",
            "loadout" => [{"name" => "Grid", "key" => "cargo_grid_s4"}]
          }]
        })

        assert_equal cargo_grid, game_files_hardpoints(@model).sole.component
      end

      test "drops sub-hardpoints that resolve to nothing at all" do
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: nil, source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        assert_empty game_files_hardpoints(@model)
      end

      # The sub-hardpoint side of the blacklist is checked against the
      # component's sc_key, not against the hardpoint name.
      test "drops sub-hardpoints whose component key is blacklisted" do
        baywall = create(:component, sc_key: "rsi_constellation_ph_baywall_left")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "wall", component: baywall, source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        assert_empty game_files_hardpoints(@model)
      end

      # QUIRK: the hidden branch never touches the hardpoint it looked up, but
      # the unconditional `hardpoint_ids << hardpoint.id if hardpoint.persisted?`
      # at the end of the loop still protects it from cleanup. So a hardpoint
      # left over from a build where the component was *not* hidden survives,
      # keeping a component the flattening was supposed to replace.
      test "keeps a pre-existing hardpoint for a now-hidden component, un-updated" do
        old_component = create(:component, sc_key: "old_door_component")
        cargo_grid = create(:component, sc_key: "cargo_grid_s4")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: cargo_grid, source: :game_files)

        stale = create(
          :hardpoint,
          parent: @model, sc_name: "hardpoint_door", component: old_component, source: :game_files
        )

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        assert Hardpoint.exists?(stale.id), "the un-updated hardpoint is protected from cleanup"
        assert_equal old_component, stale.reload.component
        assert_equal(
          ["hardpoint_door", "hardpoint_door-grid"],
          game_files_hardpoints(@model).order(:sc_name).pluck(:sc_name)
        )
      end

      # --- Blacklisting -----------------------------------------------------

      test "skips a blacklisted entry name entirely" do
        update_loadout(@model, {"loadout" => [{"name" => "aegs_retaliator_door_cap_rear"}]})

        assert_empty game_files_hardpoints(@model)
      end

      test "skips an entry whose name matches a blacklisted pattern" do
        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_fuelpod_2_console"}]})

        assert_empty game_files_hardpoints(@model)
      end

      # QUIRK: with a matching default_loadout entry the check returns early on
      # the default's key/ref alone, so the name-pattern blacklist is never
      # reached. A cosmetic console that happens to carry a default is kept.
      test "bypasses the name-pattern blacklist when a default_loadout entry matches" do
        update_loadout(@model, {
          "loadout" => [{"name" => "hardpoint_refuel_console"}],
          "default_loadout" => [{"name" => "hardpoint_refuel_console", "key" => "some_display"}]
        })

        assert_equal "hardpoint_refuel_console", game_files_hardpoints(@model).sole.sc_name
      end

      # --- Recursion --------------------------------------------------------

      test "recurses into a nested loadout with the hardpoint as the parent" do
        turret = create(:component, sc_key: "turret_s4")
        gun = create(:component, sc_key: "gun_s2")

        update_loadout(@model, {
          "loadout" => [{
            "name" => "hardpoint_turret",
            "key" => "turret_s4",
            "loadout" => [{"name" => "hardpoint_gun", "key" => "gun_s2"}]
          }]
        })

        parent = game_files_hardpoints(@model).sole
        assert_equal turret, parent.component
        assert_equal gun, game_files_hardpoints(parent).sole.component
      end

      # --- Cleanup ----------------------------------------------------------

      # This used to destroy the row. It retires it instead: the slot stays, and
      # what it loses is its row for this build -- which is what makes a load of
      # one environment stop reaching into what another one wrote, and what lets
      # a ModelPosition pointing at a dropped port survive the patch.
      test "retires game_files hardpoints the run did not touch, keeping the row" do
        create(:component, sc_key: "kept_component")
        stale = create(:hardpoint, parent: @model, sc_name: "gone", source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "kept", "key" => "kept_component"}]})

        assert Hardpoint.exists?(stale.id), "the row survives"
        assert_predicate stale.reload, :retired?
        assert_equal ["kept"], game_files_hardpoints(@model).in_build.pluck(:sc_name)
      end

      # A loadout that resolved to nothing retires everything the parent had,
      # which is what the destroy did too -- `where.not(id: [])` is `1=1`, and
      # here that is deliberate rather than the trap it is in `retire_absent`.
      test "retires everything under a parent when the loadout named nothing" do
        existing = create(:hardpoint, parent: @model, sc_name: "was_here", source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_console_catwalk"}]})

        assert Hardpoint.exists?(existing.id)
        assert_predicate existing.reload, :retired?
      end

      test "retires what sat below a slot that names nothing any more" do
        create(:component, sc_key: "roc_arm")
        create(:component, sc_key: "arbor")
        arm = {"name" => "hardpoint_arm", "key" => "roc_arm"}
        update_loadout(@model, {"loadout" => [arm.merge("loadout" => [{"name" => "hardpoint_laser", "key" => "arbor"}])]})
        slot = game_files_hardpoints(@model).sole
        laser = game_files_hardpoints(slot).sole

        update_loadout(@model, {"loadout" => [arm]})

        assert_equal [slot], @model.hardpoints.in_build.to_a
        assert_empty slot.hardpoints.in_build
        assert Hardpoint.exists?(laser.id), "the row stays, only this build's say goes"
      end

      # A slot is cached with everything below it, under its own `updated_at`.
      test "touches the slots above one it retires" do
        %w[roc_arm arbor hofstede].each { |sc_key| create(:component, sc_key:) }
        arm = {"name" => "hardpoint_arm", "key" => "roc_arm"}
        lasers = %w[arbor hofstede].map { |key| {"name" => "hardpoint_#{key}", "key" => key} }
        update_loadout(@model, {"loadout" => [arm.merge("loadout" => lasers)]})
        slot = game_files_hardpoints(@model).sole

        [[lasers.first], nil].each do |left|
          slot.update_columns(updated_at: 1.day.ago)

          update_loadout(@model, {"loadout" => [arm.merge({"loadout" => left}.compact)]})

          assert_operator slot.reload.updated_at, :>, 1.hour.ago
        end
      end

      # Ship-matrix hardpoints are the curated ones. A game-files load must not
      # reach them, or every load would wipe hand-entered data.
      test "leaves ship_matrix hardpoints alone" do
        create(:component, sc_key: "kept_component")
        curated = create(:hardpoint, parent: @model, sc_name: "curated", source: :ship_matrix)

        update_loadout(@model, {"loadout" => [{"name" => "kept", "key" => "kept_component"}]})

        assert Hardpoint.exists?(curated.id)
      end

      # The finding from the first real PTU load, and the reason for all of this.
      # It was first pinned as a bug, and every assertion in it has now
      # inverted: the two environments no longer share one set of rows in any way
      # that matters, because a load retires build rows instead of destroying
      # slots.
      #
      # `4.10.1-ptu.12578875` never exposed it -- it agrees with
      # `4.10.0-live.12519617` on every loadout, so there was nothing to destroy.
      # This is the divergence that build never had.
      test "a load for another environment leaves the first one's loadout intact" do
        create(:component, sc_key: "live_component")
        create(:component, sc_key: "ptu_component")

        loading_as("live", "1.0.0-live.1")
        update_loadout(@model, {"loadout" => [{"name" => "live_only", "key" => "live_component"}]})

        live_hardpoint = game_files_hardpoints(@model).sole
        live_build = live_hardpoint.builds.sole

        loading_as("ptu", "1.0.1-ptu.2")
        update_loadout(@model, {"loadout" => [{"name" => "ptu_only", "key" => "ptu_component"}]})

        assert Hardpoint.exists?(live_hardpoint.id), "the live slot survives the ptu load"
        assert HardpointBuild.exists?(live_build.id), "and so does what live said about it"

        # Each source sees its own loadout and only its own.
        ::ScData::Source.with(::ScData::Source.new(environment: "live", version: "1.0.0-live.1")) do
          assert_equal ["live_only"], game_files_hardpoints(@model).in_build.pluck(:sc_name)
        end

        ::ScData::Source.with(::ScData::Source.new(environment: "ptu", version: "1.0.1-ptu.2")) do
          assert_equal ["ptu_only"], game_files_hardpoints(@model).in_build.pluck(:sc_name)
        end
      end

      # A later build of the same environment is the case that still has to
      # retire: live moving on from a port means the port is gone, not that a
      # second opinion arrived.
      test "a later build of the same environment retires what it no longer names" do
        create(:component, sc_key: "old_component")
        create(:component, sc_key: "new_component")

        loading_as("live", "1.0.0-live.1")
        update_loadout(@model, {"loadout" => [{"name" => "old_slot", "key" => "old_component"}]})

        loading_as("live", "1.0.1-live.2")
        update_loadout(@model, {"loadout" => [{"name" => "new_slot", "key" => "new_component"}]})

        # `loading_as` points the loader; `in_build` is a *reader* and resolves
        # against `ScData::Source`, so the read has to name the build too.
        ::ScData::Source.with(::ScData::Source.new(environment: "live", version: "1.0.1-live.2")) do
          assert_equal ["new_slot"], game_files_hardpoints(@model).in_build.pluck(:sc_name)
        end

        assert_equal 2, game_files_hardpoints(@model).count, "both rows are still there"
      end

      # --- Dual-write --------------------------------------------------------

      test "writes a build row carrying what the slot says" do
        component = create(:component, sc_key: "torpedo_rack_s9", size: "9")

        loading_as("live", "1.0.0-live.1")
        update_loadout(@model, {"loadout" => [{
          "name" => "hardpoint_torpedo",
          "key" => "torpedo_rack_s9",
          "min_size" => "3",
          "types" => ["MissileLauncher"],
          "port_tags" => ["Eclipse_BombRack"],
          "required_tags" => ["Eclipse_BombRack"],
          "flags" => ["editable"]
        }]})

        hardpoint = game_files_hardpoints(@model).sole
        build_row = hardpoint.builds.sole

        assert_equal "live", build_row.environment
        assert_equal "1.0.0-live.1", build_row.version
        assert_equal component.id, build_row.component_id
        assert_equal 3, build_row.min_size
        assert_equal 9, build_row.max_size
        assert_equal ["MissileLauncher"], build_row.types
        assert_equal ["Eclipse_BombRack"], build_row.port_tags
        assert_equal ["Eclipse_BombRack"], build_row.required_tags
        assert_equal ["editable"], build_row.flags
      end

      # `group`, `category` and `group_key` are derived by Hardpoint's
      # `before_validation`, so they are only correct once the slot has saved --
      # which is why the build row is read off the record rather than off the
      # params the walk had in hand.
      test "carries the derived group and category onto the build row" do
        create(:component, sc_key: "shield_s2", size: "2", category: "shieldgenerator")

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_shield", "key" => "shield_s2"}]})

        hardpoint = game_files_hardpoints(@model).sole
        build_row = hardpoint.builds.sole

        assert_equal hardpoint.group, build_row.group
        assert_equal hardpoint.category, build_row.category
        assert_equal hardpoint.group_key, build_row.group_key
        assert_not_nil build_row.group
      end

      test "updates the build row in place when the same build is loaded again" do
        create(:component, sc_key: "cooler_s1", size: "1")
        create(:component, sc_key: "cooler_s3", size: "3")

        loading_as("live", "1.0.0-live.1")
        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_cooler", "key" => "cooler_s1"}]})
        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_cooler", "key" => "cooler_s3"}]})

        hardpoint = game_files_hardpoints(@model).sole
        assert_equal 1, hardpoint.builds.count
        assert_equal 3, hardpoint.builds.sole.min_size
      end

      # A `retain_only` slot exists to keep a leftover row alive through the
      # cleanup, and it describes a build where the component was not yet hidden.
      # It gets no build row, so once the cleanup retires build rows rather than
      # destroying slots, this row stops being offered -- which is a decision for
      # that step and is pinned here so it has to be made deliberately.
      test "writes no build row for a slot the walk only retains" do
        cargo_grid = create(:component, sc_key: "cargo_grid_s4")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: cargo_grid, source: :game_files)

        # The retained row has to pre-exist: `retain_only` protects a leftover
        # from the cleanup and never creates one.
        # `:without_build` on purpose: the point is a slot with no build row.
        stale = create(:hardpoint, :without_build, parent: @model, sc_name: "hardpoint_door",
          component: create(:component, sc_key: "old_door_component"), source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        assert Hardpoint.exists?(stale.id), "the leftover is still protected from cleanup"
        assert_empty stale.reload.builds

        # The slot the flattening promoted does get one -- it is part of this
        # build's loadout.
        promoted = game_files_hardpoints(@model).find_by(sc_name: "hardpoint_door-grid")
        assert_not_nil promoted.builds.sole
      end

      # `cleanup: false` is what the hidden-component flattening recurses with,
      # so a flattening pass cannot delete what its siblings just wrote.
      test "skips cleanup entirely when cleanup is false" do
        create(:component, sc_key: "kept_component")
        stale = create(:hardpoint, parent: @model, sc_name: "gone", source: :game_files)

        update_loadout(@model, {"loadout" => [{"name" => "kept", "key" => "kept_component"}]}, cleanup: false)

        assert Hardpoint.exists?(stale.id)
      end

      # --- Return value -----------------------------------------------------

      # This used to come back with the id twice for a resolved entry -- once
      # from the branch that wrote it and once from an unconditional push at the
      # end of the loop. Splitting resolution from persistence left one push per
      # slot, so the list is now what it always read as. Safe because the only
      # consumer is the `where.not(id: ...)` cleanup, which does not care.
      test "returns one id per hardpoint it touched" do
        create(:component, sc_key: "kept_component")

        ids = update_loadout(@model, {"loadout" => [{"name" => "kept", "key" => "kept_component"}]})

        assert_equal [game_files_hardpoints(@model).sole.id], ids
      end

      test "returns a single id for an entry that resolved to no component" do
        ids = update_loadout(@model, {"loadout" => [{"name" => "mystery", "key" => "absent"}]})

        assert_equal [game_files_hardpoints(@model).sole.id], ids
      end

      # QUIRK: neither key is a NoMethodError on nil rather than a no-op. Every
      # real caller passes one, so this is latent rather than live -- but it is
      # what the method does today.
      test "raises when the payload carries neither loadout nor default_loadout" do
        assert_raises(NoMethodError) { update_loadout(@model, {}) }
      end
    end
  end
end
