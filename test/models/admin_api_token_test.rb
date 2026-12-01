# frozen_string_literal: true

require "test_helper"

class AdminApiTokenTest < ActiveSupport::TestCase
  test "only a digest of the secret is stored, and the secret authenticates" do
    token = create(:admin_api_token)

    assert token.secret.start_with?("fya_")
    assert_not_equal token.secret, token.token_digest
    assert_equal token.secret.first(10), token.token_prefix
    assert_nil AdminApiToken.find(token.id).secret
    assert_equal token, AdminApiToken.authenticate(token.secret)
  end

  test "unknown, expired and revoked secrets do not authenticate" do
    expired = create(:admin_api_token, :expired)
    revoked = create(:admin_api_token, :revoked)

    assert_nil AdminApiToken.authenticate("fya_not-a-token")
    assert_nil AdminApiToken.authenticate("ghp_#{SecureRandom.hex(20)}")
    assert_nil AdminApiToken.authenticate(nil)
    assert_nil AdminApiToken.authenticate(expired.secret)
    assert_nil AdminApiToken.authenticate(revoked.secret)
  end

  test "a token without an expiry stays usable" do
    token = create(:admin_api_token, expires_in_days: nil)

    assert_nil token.expires_at
    assert_equal token, AdminApiToken.authenticate(token.secret)
  end

  test "lifetimes are limited to the presets" do
    assert build(:admin_api_token, expires_in_days: 30).valid?

    token = build(:admin_api_token, expires_in_days: 3650)
    assert_not token.valid?
    assert token.errors.added?(:expires_at, :invalid_lifetime)
  end

  test "resources must be known and held by the admin" do
    admin = create(:admin_user, resource_access: %w[feedback])

    assert build(:admin_api_token, admin_user: admin, resource_access: %w[feedback]).valid?

    not_held = build(:admin_api_token, admin_user: admin, resource_access: %w[feedback users])
    assert_not not_held.valid?
    assert not_held.errors.added?(:resource_access, :not_held, privileges: "users")

    unknown = build(:admin_api_token, resource_access: %w[nonsense])
    assert_not unknown.valid?
    assert unknown.errors.added?(:resource_access, :unknown, privileges: "nonsense")

    assert_not build(:admin_api_token, resource_access: []).valid?
  end

  test "a super admin may give a token any resource a token can use" do
    assert build(:admin_api_token, resource_access: AdminApiToken::PRIVILEGES).valid?
  end

  test "privileges a token could never use are refused" do
    token = build(:admin_api_token, resource_access: %w[feedback admins pghero])

    assert_not token.valid?
    assert token.errors.added?(:resource_access, :not_available, privileges: "admins, pghero")
  end

  test "a token listing a withdrawn privilege can still be revoked" do
    token = create(:admin_api_token)
    token.update_columns(resource_access: %w[feedback withdrawn])

    token.reload.revoke!

    assert token.reload.revoked?
    assert_nil AdminApiToken.authenticate(token.secret)
  end

  test "an unusable token is still found by its secret, but does not authenticate" do
    expired = create(:admin_api_token, :expired)

    assert_equal expired, AdminApiToken.find_by_secret(expired.secret)
    assert_nil AdminApiToken.authenticate(expired.secret)
  end

  test "read-only tokens allow only safe methods" do
    read = build(:admin_api_token)
    write = build(:admin_api_token, :read_write)

    assert read.allows_method?("GET")
    assert read.allows_method?("head")
    assert_not read.allows_method?("POST")
    assert_not read.allows_method?("DELETE")
    assert write.allows_method?("PATCH")
  end

  test "usage is written at most once per interval" do
    token = create(:admin_api_token)

    token.touch_usage!("1.2.3.4")
    first = token.reload.last_used_at
    assert_equal "1.2.3.4", token.last_used_ip

    travel 5.minutes do
      token.touch_usage!("1.2.3.4")
      assert_equal first, token.reload.last_used_at
    end

    travel 20.minutes do
      token.touch_usage!("1.2.3.4")
      assert_operator token.reload.last_used_at, :>, first
    end
  end

  test "a new address is recorded at once" do
    token = create(:admin_api_token)

    token.touch_usage!("1.2.3.4")
    travel 1.minute do
      token.touch_usage!("5.6.7.8")
      assert_equal "5.6.7.8", token.reload.last_used_ip
    end
  end
end

class AdminUserTokenScopeTest < ActiveSupport::TestCase
  test "a token narrows the admin to the privileges both of them hold" do
    admin = create(:admin_user, resource_access: %w[feedback users])
    admin.api_token = build(:admin_api_token, admin_user: admin, resource_access: %w[feedback])

    assert admin.has_access?([:feedback])
    assert_not admin.has_access?([:users])
  end

  test "alternatives are not combined across admin and token" do
    admin = create(:admin_user, resource_access: %w[users])
    admin.api_token = AdminApiToken.new(admin_user: admin, resource_access: %w[features])

    assert_not admin.has_access?([:users, :features])
  end

  test "a privilege dropped from the admin is gone from their tokens" do
    admin = create(:admin_user, resource_access: %w[feedback])
    token = create(:admin_api_token, admin_user: admin, resource_access: %w[feedback])

    admin.update!(resource_access: [])
    admin.api_token = token

    assert_not admin.has_access?([:feedback])
  end

  test "a super admin's token is not a super-admin token" do
    admin = create(:admin_user, :super_admin)
    admin.api_token = build(:admin_api_token, admin_user: admin, resource_access: %w[feedback])

    assert_not admin.super_admin?
    assert admin.has_access?([:feedback])
    assert_not admin.has_access?([:admins])
  end

  test "without a token the admin keeps every privilege" do
    admin = create(:admin_user, :super_admin)

    assert admin.super_admin?
    assert admin.has_access?([:admins])
  end
end
