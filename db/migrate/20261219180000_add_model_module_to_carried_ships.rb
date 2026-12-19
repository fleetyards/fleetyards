# frozen_string_literal: true

# The module a bundled or lent ship comes with, for a hull that takes modules.
class AddModelModuleToCarriedShips < ActiveRecord::Migration[8.1]
  def change
    add_reference :model_snub_crafts, :model_module, type: :uuid, foreign_key: {on_delete: :nullify}
    add_reference :model_loaners, :model_module, type: :uuid, foreign_key: {on_delete: :nullify}
  end
end
