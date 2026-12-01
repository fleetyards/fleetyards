# frozen_string_literal: true

json.items do
  json.array! @fleet_award_tracks, partial: "api/v1/fleet_award_tracks/fleet_award_track", as: :fleet_award_track
end
