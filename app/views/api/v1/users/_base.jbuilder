# frozen_string_literal: true

json.id user.id

json.username user.username
json.display_name user.display_name if user.display_name.present?

json.email user.email
json.unconfirmed_email user.unconfirmed_email if user.unconfirmed_email.present?

json.avatar do
  json.partial! "api/v1/shared/file", record: user, attr: :avatar
end
json.shown_avatar do
  json.partial! "api/v1/shared/file", record: user, attr: :shown_avatar
end
json.character_avatar_helmet do
  json.partial! "api/v1/shared/file", record: user, attr: :current_character_avatar_helmet
end
json.character_avatar_bare do
  json.partial! "api/v1/shared/file", record: user, attr: :current_character_avatar_bare
end
json.avatar_source user.avatar_source
json.default_outfit_id user.default_outfit_id
json.public_character_face user.public_character_face

json.rsi_handle user.rsi_handle if user.rsi_handle.present?
json.rsi_handle_verified user.rsi_handle_verified
json.rsi_handle_verified_via user.rsi_handle_verified_via if user.rsi_handle_verified?
json.citizenid_profile_url user.citizenid_profile_url if user.rsi_handle_verified?

json.discord user.discord if user.discord.present?
json.youtube user.youtube if user.youtube.present?
json.twitch user.twitch if user.twitch.present?
json.homepage user.homepage if user.homepage.present?
json.location user.location if user.location.present?
json.current_system user.current_system if user.current_system.present?
json.partial! "api/v1/locations/linked", key: :current_location, location: user.current_location
json.current_system_code user.current_system_code if user.current_system_code.present?

json.date_format user.date_format
json.public_hangar user.public_hangar
json.public_hangar_url user.public_hangar_url
json.public_hangar_loaners user.public_hangar_loaners
json.public_hangar_stats user.public_hangar_stats
json.hangar_default_sort user.hangar_default_sort
json.public_wishlist user.public_wishlist
json.public_fleet_awards user.public_fleet_awards
json.public_wishlist_url user.public_wishlist_url
json.friends_hangar user.friends_hangar
json.friends_hangar_stats user.friends_hangar_stats
json.friends_wishlist user.friends_wishlist
json.hide_owner user.hide_owner
json.new_vehicles_public user.new_vehicles_public
json.tracking user.tracking
json.show_online_status user.show_online_status

json.supporter user.supporter?
json.maintainer user.maintainer?
json.supporter_tier user.supporter_tier
json.supporter_recurring user.supporter_recurring?
json.supporter_listed user.supporter_listed
supporter_until = user.supporter_until
json.supporter_until supporter_until.iso8601 if supporter_until.present?

json.two_factor_required user.otp_required_for_login?
unless user.otp_required_for_login?
  json.two_factor_qr_code_url qrcode_api_v1_otp_url
  json.two_factor_provisioning_url user.otp_provisioning_uri(user.email, issuer: Rails.configuration.app.name)
end

json.hangar_updated_at user.hangar_updated_at.utc.iso8601 if user.hangar_updated_at.present?

json.resource_access []

json.auth_connections user.omniauth_connections.pluck(:provider)

json.password_set_manually user.password_set_manually
json.oauth_only user.oauth_only?
json.placeholder_email user.placeholder_email?

json.partial! "api/shared/dates", record: user
