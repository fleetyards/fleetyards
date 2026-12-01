# frozen_string_literal: true

json.id fleet_membership_award.id
json.award do
  json.partial! "api/v1/fleet_awards/fleet_award", fleet_award: fleet_membership_award.fleet_award
end
json.note fleet_membership_award.note
json.awarded_at fleet_membership_award.awarded_at.utc.iso8601
json.expires_at fleet_membership_award.expires_at&.utc&.iso8601
json.expired fleet_membership_award.expired?

if fleet_membership_award.awarded_by.present?
  json.awarded_by do
    json.id fleet_membership_award.awarded_by.id
    json.username fleet_membership_award.awarded_by.username
  end
else
  json.awarded_by nil
end

json.partial! "api/shared/dates", record: fleet_membership_award
