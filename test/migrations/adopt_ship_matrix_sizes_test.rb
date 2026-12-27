# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261223100000_adopt_ship_matrix_sizes.rb")

class AdoptShipMatrixSizesTest < ActiveSupport::TestCase
  def size_after_migration(size:, rsi_size:)
    model = create(:model, size:, rsi_size:)
    ActiveRecord::Migration.suppress_messages { AdoptShipMatrixSizes.new.up }
    model.reload.size
  end

  test "a ship takes the size the matrix gives it" do
    assert_equal "large", size_after_migration(size: "medium", rsi_size: "Large")
  end

  test "vehicles and snubs keep their own size" do
    assert_equal "vehicle", size_after_migration(size: "vehicle", rsi_size: "Medium")
    assert_equal "snub", size_after_migration(size: "snub", rsi_size: "Small")
  end

  test "a size the matrix leaves out or we do not know changes nothing" do
    assert_equal "medium", size_after_migration(size: "medium", rsi_size: nil)
    assert_equal "medium", size_after_migration(size: "medium", rsi_size: "Enormous")
  end
end
