# frozen_string_literal: true

require "test_helper"

module Discord
  class OpenThreadJobTest < ActiveSupport::TestCase
    CHANNEL = "111111111111111111"

    setup do
      @api = mock("Discord::ApiClient")
      ApiClient.stubs(:new).returns(@api)
    end

    test "opens a thread on the message" do
      @api.expects(:create_message_thread).with(CHANNEL, "1", {name: "Strike Op", auto_archive_duration: 10_080})

      OpenThreadJob.new.perform(CHANNEL, "1", "Strike Op")
    end

    test "cuts the name to what Discord takes" do
      @api.expects(:create_message_thread).with { |_, _, payload| payload[:name] == "#{"a" * 99}…" }

      OpenThreadJob.new.perform(CHANNEL, "1", "a" * 101)
    end

    test "gives up quietly where a retry would change nothing" do
      [400, 403, 404].each do |status|
        @api.stubs(:create_message_thread).raises(ApiClient::Error.new(status, "{}"))

        assert_nothing_raised { OpenThreadJob.new.perform(CHANNEL, "1", "Strike Op") }
      end
    end

    test "retries when Discord is unavailable" do
      @api.stubs(:create_message_thread).raises(ApiClient::Error.new(503, "oops"))

      assert_raises(ApiClient::Error) { OpenThreadJob.new.perform(CHANNEL, "1", "Strike Op") }
    end
  end
end
