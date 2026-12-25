# frozen_string_literal: true

json.array! @system_loadouts, partial: "api/v1/vehicle_loadouts/vehicle_loadout", as: :vehicle_loadout
