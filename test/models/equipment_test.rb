# frozen_string_literal: true

require "test_helper"

class EquipmentTest < ActiveSupport::TestCase
  test "generates a slug from the name" do
    equipment = create(:equipment, name: "P4-AR Rifle")

    assert_equal "p4-ar-rifle", equipment.slug
  end

  test "a shared name disambiguates on sc_key" do
    first = create(:equipment, name: "Concept Shirt", sc_key: "fio_shirt_01_01_01")
    second = create(:equipment, name: "Concept Shirt", sc_key: "fio_tiesim_shirt_01_01_01")

    assert_equal "concept-shirt-fio-tiesim-shirt-01-01-01", second.slug
    refute_equal first.slug, second.slug
  end

  test "an incumbent keeps its slug when a duplicate name arrives later" do
    incumbent = create(:equipment, name: "Ambit Coverall", sc_key: "ambit_coverall_01")
    create(:equipment, name: "Ambit Coverall", sc_key: "ambit_coverall_02")

    incumbent.update!(sc_ref: "the next import saves it again")

    assert_equal "ambit-coverall", incumbent.reload.slug
  end

  test "the database refuses two equipment rows on one slug" do
    first = create(:equipment, name: "P4-AR Rifle")
    second = create(:equipment, name: "P6-LR Sniper Rifle")

    assert_raises(ActiveRecord::RecordNotUnique) do
      second.update_column(:slug, first.slug)
    end
  end

  test "a build requires a name" do
    build = build(:equipment_build, name: nil)

    assert_not build.valid?
    assert_includes build.errors.attribute_names, :name
  end

  test "rejects a duplicate sc_key" do
    create(:equipment, sc_key: "behr_rifle_ballistic_01")
    duplicate = build(:equipment, sc_key: "behr_rifle_ballistic_01")

    assert_not duplicate.valid?
    assert_includes duplicate.errors.attribute_names, :sc_key
  end

  test ".visible leaves out skins and dev copies" do
    shown = create(:equipment)
    create(:equipment, :hidden)

    assert_equal [shown.id], Equipment.visible.pluck(:id)
  end

  # A record the export dropped keeps the values of the last build that described
  # it -- an inventory entry pointing at one has to resolve to something -- and
  # says so, rather than serving them as if they were current.
  test "a retired record reads the last build that described it, and is marked" do
    equipment = create(:equipment, :without_build, name: "Column Name")
    create(
      :equipment_build,
      equipment:, environment: ScData::Source.environment,
      version: "0.0.1-live.1", name: "Behring P4-AR", size: "3"
    )
    # Something else has to carry the configured build. With nothing loaded at
    # it, `ScData::Source#served` falls back to the newest build there is --
    # which in a test that creates exactly one is the very build it means to
    # call retired.
    create(:equipment_build, equipment: create(:equipment, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert_equal "Behring P4-AR", equipment.reload.name
    assert_equal "3", equipment.size
    assert_predicate equipment, :retired?
  end

  test "a record in the current build reads that build, and is not retired" do
    equipment = create(:equipment, :without_build, name: "Column Name")
    create(:equipment_build, equipment:, name: "Behring P4-AR")

    assert_equal "Behring P4-AR", equipment.reload.name
    assert_not_predicate equipment, :retired?
  end

  test "the current build wins over an earlier one" do
    equipment = create(:equipment, :without_build)
    create(:equipment_build, equipment:, version: "0.0.1-live.1", size: "1")
    create(:equipment_build, equipment:, size: "4")

    assert_equal "4", equipment.reload.size
  end

  # Preloaded for a whole page of rows, so it has to come back as one build per
  # record rather than every build the environment retains.
  test "#last_build preloads only the newest build of each record" do
    equipment = create(:equipment, :without_build)
    travel_to(2.days.ago) { create(:equipment_build, equipment:, version: "0.0.1-live.1", name: "Oldest") }
    travel_to(1.day.ago) { create(:equipment_build, equipment:, version: "0.0.2-live.1", name: "Newer") }
    other = create(:equipment)

    rows = Equipment.where(id: [equipment.id, other.id]).includes(:last_build).index_by(&:id)

    assert_equal "Newer", rows[equipment.id].last_build.name
    assert_equal other.build, rows[other.id].last_build
    assert_equal 2, EquipmentBuild.newest.where(equipment_id: [equipment.id, other.id]).count
  end

  # The facts are not on the row any more; a record no build describes has none.
  test "a record with no build at all has no facts" do
    equipment = create(:equipment, :without_build)

    assert_nil equipment.reload.name
    assert_nil equipment.manufacturer
    assert_predicate equipment, :retired?
  end

  test "an item only another environment has shipped reads that environment's build" do
    equipment = create(:equipment, :without_build)
    create(:equipment_build, equipment:, environment: "elsewhere", name: "Preview Rifle")

    assert_equal "Preview Rifle", equipment.reload.name
  end

  test "the manufacturer is the build's" do
    manufacturer = create(:manufacturer)
    equipment = create(:equipment, manufacturer:)

    assert_equal manufacturer, equipment.reload.manufacturer
  end

  # An enum-backed fact has to read as its name from the build too, not as the
  # integer the column stores.
  test "an enum fact read off the build keeps its name" do
    equipment = create(:equipment, :without_build)
    create(:equipment_build, equipment:, slot: :torso)

    assert_equal "torso", equipment.reload.slot
  end

  # Without this the reader would go on serving the build's old value.
  test "#update_with_facts writes the correction to the build as well" do
    equipment = create(:equipment, name: "Typo")

    assert equipment.update_with_facts({name: "Corrected"})

    assert_equal "Corrected", equipment.reload.name
    assert_equal "Corrected", equipment.build.name
  end

  # The build it would land on is the last one it had, which nothing serves or
  # loads again, so the edit is refused rather than landing nowhere.
  test "#update_with_facts refuses a fact edit on a retired record" do
    equipment = create(:equipment, :without_build)
    old = create(:equipment_build, equipment:, version: "0.0.1-live.1", name: "Old Name")
    # As above: without a configured build to serve, the old one below is what
    # gets served and nothing is retired.
    create(:equipment_build, equipment: create(:equipment, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert_not equipment.update_with_facts({name: "Corrected"})

    assert_includes equipment.errors.details[:base], {error: :not_in_current_build}
    assert_equal "Old Name", old.reload.name
  end

  # The admin form sends every fact on every save, so a retired item has to
  # accept the ones it already has.
  test "#update_with_facts saves a retired record when its facts are unchanged" do
    equipment = create(:equipment, :without_build)
    create(:equipment_build, equipment:, version: "0.0.1-live.1", name: "Old Name", size: "2", slot: :torso)
    create(:equipment_build, equipment: create(:equipment, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert equipment.reload.update_with_facts({name: "Old Name", size: "2", slot: "torso", sc_ref: "fixed_ref"})

    assert_equal "fixed_ref", equipment.reload.sc_ref
  end

  test "#update_with_facts renames the slug along with the build" do
    equipment = create(:equipment, name: "Typo Rifle")

    assert equipment.update_with_facts({name: "Corrected Rifle"})

    assert_equal "corrected-rifle", equipment.reload.slug
  end

  test "#update_with_facts refuses a blank name" do
    equipment = create(:equipment, name: "Kept")

    assert_not equipment.update_with_facts({name: ""})

    assert_includes equipment.errors.attribute_names, :name
    assert_equal "Kept", equipment.reload.name
  end

  test ".current_version narrows to the patch the game ships, or opts out" do
    current = create(:equipment)
    retired = create(:equipment, version: "0.0.1-live.1")

    assert_equal [current.id], Equipment.current_version.pluck(:id)
    assert_includes Equipment.current_version(false).pluck(:id), retired.id
  end

  test ".item_types leaves out types only older patches carried" do
    create(:equipment, item_type: "assault_rifle")
    create(:equipment, item_type: "toy_pistol", version: "0.0.1-live.1")

    assert_equal ["assault_rifle"], Equipment.item_types
  end

  test ".item_types lists what the visible rows carry" do
    create(:equipment, item_type: "assault_rifle")
    create(:equipment, item_type: "assault_rifle")
    create(:equipment, :attachment, item_type: "weapon_scope")
    create(:equipment, :hidden, item_type: "toy_pistol")

    assert_equal %w[assault_rifle weapon_scope], Equipment.item_types
  end

  test ".item_type_filters falls back to a title-cased label without a translation" do
    create(:equipment, item_type: "newfangled_blaster")

    filter = Equipment.item_type_filters.find { |f| f.value == "newfangled_blaster" }

    assert_equal "Newfangled Blaster", filter.label
    assert_equal "item_type", filter.category
  end

  # A class CIG adds between builds should load rather than raise, which is why
  # these are strings and not enums.
  test "accepts a weapon class the game files invent later" do
    equipment = build(:equipment, weapon_class: "plasma")

    assert_predicate equipment, :valid?
  end

  # Everything below sets a build value that *disagrees* with the column. While
  # both are written they are identical, so a filter reading the wrong one still
  # passes every other test in this file -- disagreement is the only way to show
  # which side answered.
  test ".visible hides what the build hides, whatever the column says" do
    equipment = create(:equipment, :without_build, hidden: false)
    create(:equipment_build, equipment:, hidden: true)

    assert_empty Equipment.visible.pluck(:id)
  end

  test ".visible shows what the build shows, whatever the column says" do
    equipment = create(:equipment, :without_build, hidden: true)
    create(:equipment_build, equipment:, hidden: false)

    assert_equal [equipment.id], Equipment.visible.pluck(:id)
  end

  test "a text filter matches the name the build carries" do
    equipment = create(:equipment, :without_build, name: "Column Name")
    create(:equipment_build, equipment:, name: "Behring P4-AR")

    result = Equipment.with_facts.ransack(name_cont: "Behring").result

    assert_equal [equipment.id], result.pluck(:id)
  end

  test "a type filter follows the build, not the column" do
    equipment = create(:equipment, :without_build, item_type: "old_type")
    create(:equipment_build, equipment:, item_type: "assault_rifle")

    assert_equal [equipment.id], Equipment.with_facts.ransack(item_type_eq: "assault_rifle").result.pluck(:id)
    assert_empty Equipment.with_facts.ransack(item_type_eq: "old_type").result.pluck(:id)
  end

  # The ransacker has to keep its formatter, or the enum name never reaches the
  # integer the column stores.
  test "an enum filter follows the build" do
    equipment = create(:equipment, :without_build, slot: nil)
    create(:equipment_build, equipment:, slot: :torso)

    assert_equal [equipment.id], Equipment.with_facts.ransack(slot_in: ["torso"]).result.pluck(:id)
  end

  # Without `type: :decimal` this compares strings, and "900" >= "500" only holds
  # by accident of the digits.
  test "a numeric filter compares the build value as a number" do
    equipment = create(:equipment, :without_build, range: 100)
    create(:equipment_build, equipment:, range: 900)

    assert_equal [equipment.id], Equipment.with_facts.ransack(range_gteq: 500).result.pluck(:id)
    assert_empty Equipment.with_facts.ransack(range_lteq: 200).result.pluck(:id)
  end

  # The reader falls back to the column for a record no load ever described, so
  # the filter has to as well on the path that shows such a record -- or an admin
  # cannot find what they just created.
  # And is left out of the catalogue, which is what makes the fallback droppable
  # on the fast path: nothing the current build does not describe is in it.
  test "the current catalogue leaves out a record with no build" do
    create(:equipment, :without_build, item_type: "hand_made")

    assert_empty Equipment.with_facts.ransack(item_type_eq: "hand_made").result.pluck(:id)
  end

  # An older build's values answer for a retired record, the same order `#facts`
  # picks, so the two cannot disagree.
  test "the fallback join resolves a retired record to its last build" do
    equipment = create(:equipment, :without_build, item_type: "column_type")
    create(:equipment_build, equipment:, version: "0.0.1-live.1", item_type: "old_type")

    assert_equal [equipment.id], Equipment.with_facts(false).ransack(item_type_eq: "old_type").result.pluck(:id)
    assert_empty Equipment.with_facts(false).ransack(item_type_eq: "column_type").result.pluck(:id)
  end

  test "sorting orders by the name the build carries" do
    first = create(:equipment, :without_build, name: "Zulu Column")
    second = create(:equipment, :without_build, name: "Alpha Column")
    create(:equipment_build, equipment: first, name: "Alpha Build")
    create(:equipment_build, equipment: second, name: "Zulu Build")

    assert_equal [first.id, second.id], Equipment.ordered_by_name.pluck(:id)
  end

  test "the facet lists come from the build" do
    equipment = create(:equipment, :without_build, item_type: "old_type", weapon_class: "old_class")
    create(:equipment_build, equipment:, item_type: "assault_rifle", weapon_class: "ballistic")

    assert_equal ["assault_rifle"], Equipment.item_types
    assert_equal ["ballistic"], Equipment.weapon_classes
    assert_equal ["weapon"], Equipment.equipment_types
  end

  # The admin filter, as opposed to the `visible` scope -- a different path to
  # the same fact, and the only one that goes through ransack.
  test "the hidden filter follows the build" do
    equipment = create(:equipment, :without_build, hidden: false)
    create(:equipment_build, equipment:, hidden: true)

    assert_equal [equipment.id], Equipment.with_facts.ransack(hidden_eq: true).result.pluck(:id)
    assert_empty Equipment.with_facts.ransack(hidden_eq: false).result.pluck(:id)
  end

  test "the facet lists leave out what only a hidden build carries" do
    equipment = create(:equipment, :without_build)
    create(:equipment_build, equipment:, item_type: "dev_only", hidden: true)

    assert_empty Equipment.item_types
  end
end
