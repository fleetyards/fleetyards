# frozen_string_literal: true

require "test_helper"

module Overlay
  class PublisherSettingsTest < ActiveSupport::TestCase
    STORE = {
      "service" => "S3", "endpoint" => "https://de-s3.example", "access_key_id" => "zone",
      "secret_access_key" => "b-secret", "bucket" => "zone", "region" => "de", "public" => true
    }.freeze

    private def service_configurations(configs)
      ActiveStorage::Blob.services
      Rails.configuration.active_storage.stubs(:service_configurations).returns(configs)
    end

    test ".settings follows the cloud service" do
      service_configurations("cloud" => STORE)

      assert_equal [
        {endpoint: "https://de-s3.example", access_key_id: "zone", secret_access_key: "b-secret", bucket: "zone", region: "de"}
      ], Publisher.settings
    end

    test ".configured? needs every value of every store" do
      assert Publisher.configured?([STORE.symbolize_keys])
      refute Publisher.configured?([STORE.symbolize_keys.merge(endpoint: nil)])
      refute Publisher.configured?([])
    end

    test ".configured? is false for the unconfigured cloud service of a test run" do
      refute Publisher.configured?
    end
  end
end
