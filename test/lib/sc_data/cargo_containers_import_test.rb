# frozen_string_literal: true

require "test_helper"

module ScData
  class CargoContainersImportTest < ActiveSupport::TestCase
    setup do
      @gold = create(:commodity, sc_key: "items_commodities_gold")
      @tin = create(:commodity, sc_key: "items_commodities_tin")
      @logged = []
    end

    private def import(*containers)
      store = stub(cargo_containers: {"containers" => containers})

      CargoContainersImport.new(store, logger: ->(level, message) { @logged << [level, message] }).call
    end

    private def row(key, **attributes)
      {"key" => key, "name" => key.humanize, "size" => 8, "default" => false, "commodities" => []}.merge(attributes.stringify_keys)
    end

    test "records each look with the commodities hauled in it" do
      import(
        row("crate_metal_8scu", default: true, commodities: %w[items_commodities_gold items_commodities_TIN]),
        row("crate_metal_eighth", size: 0.125, commodities: %w[items_commodities_gold])
      )

      metal = CargoContainer.find_by!(sc_key: "crate_metal_8scu")

      assert_equal 8, metal.size
      assert metal.default
      assert_equal [@gold, @tin].to_set, metal.commodities.to_set
      assert_equal 0.125, CargoContainer.find_by!(sc_key: "crate_metal_eighth").size
    end

    test "follows a mapping that changed" do
      import(row("crate_metal_8scu", default: true, commodities: %w[items_commodities_gold]), row("crate_gas_8scu"))
      import(row("crate_gas_8scu", default: true, commodities: %w[items_commodities_gold]))

      assert_equal [], CargoContainer.find_by!(sc_key: "crate_metal_8scu").commodities
      assert_equal [@gold], CargoContainer.find_by!(sc_key: "crate_gas_8scu").commodities
      assert_equal ["crate_gas_8scu"], CargoContainer.where(default: true).pluck(:sc_key)
    end

    test "gives a commodity one look per size" do
      import(
        row("crate_metal_8scu", commodities: %w[items_commodities_gold]),
        row("crate_gas_8scu", commodities: %w[items_commodities_gold])
      )

      assert_equal ["crate_metal_8scu"], @gold.cargo_container_commodities.map { |link| link.cargo_container.sc_key }
      assert_equal [:warn], @logged.map(&:first)
    end

    test "leaves a container that is listed as equipment to the equipment" do
      create(:equipment, sc_key: "carryable_tbo_inventorycontainer_8scu")

      import(row("carryable_tbo_inventorycontainer_8scu"), row("crate_gas_8scu"))

      assert_equal ["crate_gas_8scu"], CargoContainer.pluck(:sc_key)
    end

    test "skips a malformed container and names a commodity it does not know" do
      import(row("crate_gas_8scu", commodities: %w[items_commodities_nope]), row("crate_bad", size: "8"), "nonsense")

      assert_equal ["crate_gas_8scu"], CargoContainer.pluck(:sc_key)
      assert_equal [:warn, :warn, :info], @logged.map(&:first)
    end

    test "keeps what it has while a build has no mapping" do
      import(row("crate_gas_8scu", default: true))

      CargoContainersImport.new(stub(cargo_containers: nil), logger: ->(*) {}).call

      assert CargoContainer.find_by!(sc_key: "crate_gas_8scu").default
    end

    test "refuses a mapping without containers" do
      import(row("crate_gas_8scu", default: true))

      assert_raises(ArgumentError) { import }
      assert CargoContainer.find_by!(sc_key: "crate_gas_8scu").default
    end
  end
end
