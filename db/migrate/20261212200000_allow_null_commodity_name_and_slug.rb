# frozen_string_literal: true

# The name lives on the commodity's builds now, and the row is written before
# its first build, so neither the name nor the slug made from it exists yet at
# that first save.
class AllowNullCommodityNameAndSlug < ActiveRecord::Migration[8.1]
  def change
    change_column_null :commodities, :name, true
    change_column_null :commodities, :slug, true
  end
end
