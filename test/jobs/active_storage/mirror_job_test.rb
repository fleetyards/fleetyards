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

  test "a copy that never goes through is reported once and not raised again" do
    ActiveStorage::Blob.service.stubs(:mirror).raises(Aws::S3::Errors::Http502Error.new(nil, ""))
    Appsignal.expects(:report_error).with(instance_of(Aws::S3::Errors::Http502Error)).once

    ActiveStorage::MirrorJob.perform_now("key", checksum: "checksum")
    9.times { ActiveJob::Base.execute(enqueued_jobs.pop.stringify_keys) }

    assert_empty enqueued_jobs
  end
end
