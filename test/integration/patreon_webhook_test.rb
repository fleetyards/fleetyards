# frozen_string_literal: true

require "test_helper"

# Lives outside test/integration/api/v1 on purpose: this is Patreon's callback
# surface, not public API, so it must not contribute to the generated OpenAPI
# schema.
class PatreonWebhookTest < ActionDispatch::IntegrationTest
  PATH = "/patreon/webhook"
  SECRET = "patreon-webhook-secret"
  BODY = {data: {type: "member", id: "member-1"}}.to_json

  setup do
    stub_secret(SECRET)
    PatreonSupporterSyncJob.jobs.clear
  end

  def stub_secret(value)
    Rails.app.creds.stubs(:option).with(:patreon, :webhook_secret).returns(value)
  end

  def sign(body, secret: SECRET)
    OpenSSL::HMAC.hexdigest("MD5", secret, body)
  end

  def post_webhook(body: BODY, signature: sign(BODY))
    headers = {"Content-Type" => "application/json", "X-Patreon-Event" => "members:create"}
    headers["X-Patreon-Signature"] = signature if signature

    post PATH, params: body, headers:
  end

  test "schedules a sync for a signed event" do
    post_webhook

    assert_response :ok
    assert_equal 1, PatreonSupporterSyncJob.jobs.size
  end

  test "refuses a wrong signature" do
    post_webhook(signature: sign(BODY, secret: "another-secret"))

    assert_response :unauthorized
    assert_empty PatreonSupporterSyncJob.jobs
  end

  test "refuses a body the signature does not cover" do
    post_webhook(body: {data: {id: "member-2"}}.to_json)

    assert_response :unauthorized
    assert_empty PatreonSupporterSyncJob.jobs
  end

  test "refuses a missing signature" do
    post_webhook(signature: nil)

    assert_response :unauthorized
    assert_empty PatreonSupporterSyncJob.jobs
  end

  # Anyone can sign with an empty key.
  test "refuses everything when no secret is configured" do
    stub_secret(nil)

    post_webhook(signature: sign(BODY, secret: ""))

    assert_response :unauthorized
    assert_empty PatreonSupporterSyncJob.jobs
  end
end
