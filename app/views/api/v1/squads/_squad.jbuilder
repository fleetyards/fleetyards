# frozen_string_literal: true

statuses = squad.statuses
users = User.where(id: squad.member_ids).with_attached_avatar.order(:username)

json.code squad.code
json.created_by_id squad.created_by_id
json.created_at squad.created_at
json.expires_at squad.expires_at
if (event = squad.event)
  json.event do
    json.id event["id"]
    json.occurrence_date event["occurrence_date"]
    json.title event["title"]
    json.ends_at event["ends_at"]
  end
else
  json.event nil
end
json.members users do |user|
  entry = statuses[user.id]
  json.user do
    json.partial! "api/v1/squads/user", user:
  end
  json.status entry&.dig("status")
  json.at entry&.dig("at")
end
