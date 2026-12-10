# frozen_string_literal: true

# A commodity is hauled in this container.
class CargoContainerCommodity < ApplicationRecord
  belongs_to :cargo_container
  belongs_to :commodity
end
