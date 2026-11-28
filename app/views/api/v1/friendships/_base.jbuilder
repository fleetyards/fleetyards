# frozen_string_literal: true

# `state` and `direction` are answers about one of the two parties rather than
# properties of the row. In particular a request the other side ignored reads
# as `pending` here, exactly as an unanswered one does -- see
# `PartyRelationship#state_for`.
other = friendship.other_party_for(party)

json.id friendship.id
json.state friendship.state_for(party)
json.direction (friendship.requester_id == party&.id) ? "outgoing" : "incoming"

json.user do
  json.id other&.id
  json.username other&.username
  json.avatar do
    json.partial! "api/v1/shared/file", record: other, attr: :shown_avatar
  end

  # The same audience `Public::UserPolicy#show?` gives the public profile,
  # with the accepted row standing in for its friendship lookup.
  hangar_visible = other.present? && (other.public_hangar? || (friendship.accepted? && other.friends_hangar?))
  json.hangar_visible hangar_visible

  if hangar_visible
    json.display_name other.display_name if other.display_name.present?
    json.rsi_handle other.rsi_handle
    json.rsi_handle_verified_via other.rsi_handle_verified_via if other.rsi_handle_verified?
    json.citizenid_profile_url other.citizenid_profile_url
    json.homepage other.homepage
    json.discord other.discord
    json.youtube other.youtube
    json.twitch other.twitch
  end

  # Only once both sides have agreed. A row that is still pending, or that was
  # declined or ignored, says nothing about when the other party was last here
  # -- and an ignore that leaks activity is an ignore the requester can detect.
  if friendship.accepted?
    json.last_active_at other&.last_active_at&.utc&.iso8601

    online = online_status_for(other)
    json.online online unless online.nil?

    # Where they are in the game, linked where it is one of our places.
    json.current_system other&.current_system.presence
    json.partial! "api/v1/locations/linked", key: :current_location, location: other&.current_location
  end
end

json.accepted_at friendship.accepted_at&.utc&.iso8601
json.partial! "api/shared/dates", record: friendship
