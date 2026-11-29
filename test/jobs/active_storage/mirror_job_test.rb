# frozen_string_literal: true

require "test_helper"

class ActiveStorage::MirrorJobTest < ActiveJob::TestCase
  setup do
    @adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
  end

  teardown do
    ActiveJob::Base.queue_adapter = @adapter
  end

  test "a mirror store that is briefly unavailable is tried again later rather than failing" do
    ActiveStorage::Blob.service.stubs(:mirror).raises(Aws::S3::Errors::ServiceUnavailable.new(nil, "busy"))

    assert_enqueued_with(job: ActiveStorage::MirrorJob) do
      ActiveStorage::MirrorJob.perform_now("key", checksum: "checksum")
    end
  end

  test "a purge that hits a busy store is tried again later" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("x"), filename: "x.txt")
    ActiveStorage::Blob.any_instance.stubs(:purge).raises(Aws::S3::Errors::SlowDown.new(nil, "slow down"))

    assert_enqueued_with(job: ActiveStorage::PurgeJob) do
      ActiveStorage::PurgeJob.perform_now(blob)
    end
  end
end
