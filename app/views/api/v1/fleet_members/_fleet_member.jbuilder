# frozen_string_literal: true

# The fleet's verification is in the key: whether the member's own flag is shown
# depends on it, and proving or losing the SID does not touch the membership.
# So are the user's handle verification and the read of their org list, which
# touch neither, to the microsecond, and the flag itself: a change can land
# within the second of the last write.
# The role is in the key too: a renamed role touches only the fleet.
json.cache! ["v11", member, member.fleet_role, member.user.avatar_cache_key, member.verified?, member.fleet.rsi_verification_cache_key, member.user.rsi_handle_verification_cache_key, member.user.rsi_organizations_cache_key, member.user.current_system_code, member.user.current_system, member.user.current_location&.link_cache_key].compact do
  json.partial! "api/v1/fleet_members/base", member: member
end

# Outside the fragment, which every reader shares: a role may read the roster
# without reading squadrons. Rendered fresh, the badges also follow a squadron
# renamed or reordered without touching the membership.
if squadrons_readable_in?(member.fleet_id)
  json.squadrons do
    # Ordinary squadrons before teams, then the fleet's own order. A member holds
    # at most one ordinary squadron, so the first of these is the one the roster
    # badges them with -- their squadron, not whichever team sorts first.
    squadron_memberships = member.fleet_squadron_memberships.sort_by do |squadron_membership|
      squadron = squadron_membership.fleet_squadron
      [squadron.team? ? 1 : 0, squadron.rank]
    end

    json.array! squadron_memberships do |squadron_membership|
      squadron = squadron_membership.fleet_squadron
      json.id squadron.id
      json.name squadron.name
      json.slug squadron.slug
      json.color squadron.color
      json.team squadron.team
      json.membership_created_at squadron_membership.created_at.utc.iso8601
      json.role do
        json.partial! "api/v1/fleet_squadron_roles/base", fleet_squadron_role: squadron_membership.fleet_squadron_role
      end

      # The roster draws the mark rather than the name, and at that size the mark
      # is the square one.
      if squadron.icon.attached?
        json.icon do
          json.partial! "api/v1/shared/file", record: squadron, attr: :icon
        end
      else
        json.icon nil
      end
    end
  end
end

# Outside the fragment for the same reason as the squadrons. Ids only: the
# reader has the fleet's awards already, and a row stays small.
if fleet_awards_readable_in?(member.fleet)
  json.awards member.fleet_membership_awards do |membership_award|
    json.id membership_award.id
    json.award_id membership_award.fleet_award_id
    json.expires_at membership_award.expires_at&.utc&.iso8601
    json.expired membership_award.expired?
  end
end

# Outside the fragment: the key is the membership, and nothing about presence
# touches it. Absent rather than false when the reader is not entitled to an
# answer -- an omission and a claim that somebody is offline differ.
online = online_status_for(member.user)
json.online online unless online.nil?

json.is_destroy_allowed(local_assigns.fetch(:is_destroy_allowed, false))

# Outside the fragment too: whether the reader may move this member depends on
# the reader's own rank. Absent where nobody is reading, as on a broadcast.
rank_actions = controller.rank_actions_for(member) if controller.respond_to?(:rank_actions_for)
if rank_actions
  json.can_promote rank_actions[:promote]
  json.can_demote rank_actions[:demote]
end

if local_assigns.fetch(:with_capabilities, false)
  json.capabilities member.capabilities.transform_keys { |key| key.to_s.camelize(:lower) }
end
