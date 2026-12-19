# frozen_string_literal: true

require "test_helper"

# A token connection reaches only the channels that name the scope it carries.
# Each of these streams the whole account for `current_user` and checks
# nothing else, which is what the default refusal exists for.
module OauthTokenChannelAccess
  def self.included(base)
    base.setup do
      @user = create(:user)
    end
  end

  def token_with(scopes)
    create(:oauth_access_token, resource_owner_id: @user.id, scopes:)
  end

  def test_refuses_a_token_connection_whatever_its_scopes
    stub_connection(current_user: @user, oauth_token: token_with("public hangar hangar:read fleet fleet:read game:live"))

    subscribe

    assert subscription.rejected?
  end

  def test_still_accepts_a_session_connection
    stub_connection(current_user: @user, oauth_token: nil)

    subscribe

    assert subscription.confirmed?
  end
end

class HangarChannelOauthTokenTest < ActionCable::Channel::TestCase
  tests HangarChannel
  include OauthTokenChannelAccess
end

class FleetMembersChannelOauthTokenTest < ActionCable::Channel::TestCase
  tests FleetMembersChannel
  include OauthTokenChannelAccess
end

class UserNotificationsChannelOauthTokenTest < ActionCable::Channel::TestCase
  tests UserNotificationsChannel
  include OauthTokenChannelAccess
end
