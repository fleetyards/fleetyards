# frozen_string_literal: true

# The look a variant leaves the factory in is not a paint anyone can buy or
# earn. The game files list each as a livery that fits the whole series, and
# each became a paint on every ship of it before the import learned to skip
# them. Hidden rather than deleted, so a ship already wearing one keeps it.
class HideStockLiveryPaints < ActiveRecord::Migration[8.1]
  LIVERIES = [
    "Dragonfly Black Livery",
    "Dragonfly Yellowjacket Livery",
    "Gladius Pirate Livery",
    "Gladius Valiant Livery",
    "Mustang Beta Livery",
    "Mustang Delta Livery",
    "Mustang Gamma Livery",
    "Reliant Mako Livery",
    "Reliant Sen Livery",
    "Reliant Tana Livery"
  ].freeze

  def up
    stock_liveries.where(hidden: false).find_each { |paint| paint.update!(hidden: true) }
  end

  def down
    stock_liveries.where(hidden: true).find_each { |paint| paint.update!(hidden: false) }
  end

  # One with a store image is a paint RSI sells under the same name.
  private def stock_liveries
    ModelPaint
      .where(component_id: Component.where(category: "paints", name: LIVERIES).select(:id))
      .where.missing(:store_image_attachment)
  end
end
