# frozen_string_literal: true

json.items do
  json.array! @fleet_membership_awards, partial: "api/v1/fleet_membership_awards/fleet_membership_award", as: :fleet_membership_award
end
