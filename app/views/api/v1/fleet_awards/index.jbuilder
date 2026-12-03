# frozen_string_literal: true

json.items do
  json.array! @fleet_awards, partial: "api/v1/fleet_awards/fleet_award", as: :fleet_award
end
