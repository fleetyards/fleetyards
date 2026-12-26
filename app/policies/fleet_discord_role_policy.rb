# frozen_string_literal: true

# The role list is what a role is picked from, so it is readable by whoever may
# pick one: the join role belongs to whoever may hand out invites, the member
# role to whoever manages the fleet's Discord settings, and an event's ping to
# whoever may aim it.
class FleetDiscordRolePolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership&.has_access?([
      *FleetMembership::CAPABILITY_PRIVILEGES[:create_invites],
      *FleetMembership::CAPABILITY_PRIVILEGES[:set_event_discord_pings]
    ].uniq) || false
  end
end
