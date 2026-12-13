# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261212210000_delete_buildless_components.rb")

class DeleteBuildlessComponentsTest < ActiveSupport::TestCase
  def buildless
    create(:component, :without_build, sc_ref: SecureRandom.uuid)
  end

  def child_of(parent, **attributes)
    create(:hardpoint, :without_build, parent:, source: :game_files, **attributes)
  end

  def run_migration
    ActiveRecord::Migration.suppress_messages { DeleteBuildlessComponents.new.up }
  end

  test "a component no build describes is deleted, whatever its sc_ref" do
    gone = [buildless, create(:component, :without_build, sc_ref: nil)]

    run_migration

    assert_empty Component.where(id: gone.map(&:id))
  end

  test "a component a build describes is kept" do
    described = create(:component)

    run_migration

    assert Component.exists?(described.id)
  end

  test "its own child hardpoints go with it" do
    parent = buildless
    child = child_of(parent)

    run_migration

    assert_not Component.exists?(parent.id)
    assert_not Hardpoint.exists?(child.id)
  end

  test "a component loaded into one of those child hardpoints goes as well" do
    parent = buildless
    loaded = buildless
    child_of(parent, component: loaded)

    run_migration

    assert_empty Component.where(id: [parent.id, loaded.id])
  end

  test "a component with a build loaded into a child hardpoint stays, and the hardpoint goes" do
    parent = buildless
    loaded = create(:component)
    child = child_of(parent, component: loaded)

    run_migration

    assert Component.exists?(loaded.id)
    assert_not Hardpoint.exists?(child.id)
  end

  test "a component loaded into a ship's hardpoint is kept" do
    loaded = buildless
    create(:hardpoint, component: loaded)

    run_migration

    assert Component.exists?(loaded.id)
  end

  test "a child hardpoint a build describes keeps itself and its component" do
    parent = buildless
    child = child_of(parent)
    create(:hardpoint_build, hardpoint: child)

    run_migration

    assert Component.exists?(parent.id)
    assert Hardpoint.exists?(child.id)
  end

  test "a child hardpoint a crew position sits in keeps its component" do
    parent = buildless
    create(:model_position, hardpoint: child_of(parent))

    run_migration

    assert Component.exists?(parent.id)
  end

  # A kept parent keeps the component loaded into its child slot in turn.
  test "a kept component keeps what is loaded into its child hardpoints" do
    parent = buildless
    loaded = buildless
    create(:hardpoint_build, hardpoint: child_of(parent))
    child_of(parent, component: loaded)

    run_migration

    assert_equal 2, Component.where(id: [parent.id, loaded.id]).count
  end

  test "a nested hardpoint goes with the tree it hangs in" do
    parent = buildless
    child = child_of(parent)
    grandchild = child_of(child)

    run_migration

    assert_not Component.exists?(parent.id)
    assert_empty Hardpoint.where(id: [child.id, grandchild.id])
  end

  test "a nested hardpoint a build describes keeps the tree above it" do
    parent = buildless
    child = child_of(parent)
    grandchild = child_of(child)
    create(:hardpoint_build, hardpoint: grandchild)

    run_migration

    assert Component.exists?(parent.id)
    assert_equal 2, Hardpoint.where(id: [child.id, grandchild.id]).count
  end

  # Derived from the export like the builds, and deleted with the component.
  test "a hardpoint transform does not keep a component" do
    parent = buildless
    ComponentHardpointTransforms.create!(component: parent, data: {})

    run_migration

    assert_not Component.exists?(parent.id)
  end

  test "a component something prices is kept" do
    priced = buildless
    create(:item_price, item: priced)

    run_migration

    assert Component.exists?(priced.id)
  end

  test "a component's own history does not keep it" do
    edited = buildless
    PaperTrail::Version.create!(item: edited, event: "update")

    run_migration

    assert_not Component.exists?(edited.id)
  end
end
