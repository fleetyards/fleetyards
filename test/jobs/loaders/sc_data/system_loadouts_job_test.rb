# frozen_string_literal: true

require "test_helper"

module Loaders
  module ScData
    class SystemLoadoutsJobTest < ActiveJob::TestCase
      test "#perform loads the system loadouts" do
        ::ScData::Loader::SystemLoadoutsLoader.any_instance.expects(:all).once

        ::Loaders::ScData::SystemLoadoutsJob.new.perform
      end

      test "#perform goes back on the queue while a full load holds the lock" do
        ActiveRecord::Base.stubs(:with_advisory_lock_result)
          .returns(WithAdvisoryLock::Result.new(lock_was_acquired: false))
        ::ScData::Loader::SystemLoadoutsLoader.expects(:new).never

        ::Loaders::ScData::SystemLoadoutsJob.jobs.clear
        ::Loaders::ScData::SystemLoadoutsJob.new.perform

        assert_equal 1, ::Loaders::ScData::SystemLoadoutsJob.jobs.size
      end
    end
  end
end
