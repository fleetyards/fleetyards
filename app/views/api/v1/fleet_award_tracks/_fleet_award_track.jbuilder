# frozen_string_literal: true

json.id fleet_award_track.id
json.name fleet_award_track.name
json.catalogue_key fleet_award_track.catalogue_key

json.partial! "api/shared/dates", record: fleet_award_track
