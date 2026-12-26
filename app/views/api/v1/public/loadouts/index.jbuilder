# frozen_string_literal: true

json.items do
  json.array! @loadouts, partial: "api/v1/public/loadouts/loadout", as: :loadout
end
json.partial! "api/shared/meta", result: @loadouts
