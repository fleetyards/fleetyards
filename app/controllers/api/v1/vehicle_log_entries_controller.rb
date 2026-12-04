# frozen_string_literal: true

module Api
  module V1
    class VehicleLogEntriesController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: -> { warden.authenticate?(scope: :user) },
        only: %i[index]
      before_action -> { doorkeeper_authorize! "hangar", "hangar:write" },
        unless: -> { warden.authenticate?(scope: :user) },
        except: %i[index]

      before_action :set_vehicle
      before_action :set_log_entry, only: %i[update destroy]

      def index
        authorize! with: VehicleLogEntryPolicy

        @log_entries = @vehicle.log_entries.chronological
        @log_entries = @log_entries.without_test_channels unless ActiveModel::Type::Boolean.new.cast(params[:include_test_channels])
      end

      def create
        authorize! with: VehicleLogEntryPolicy

        @log_entry = @vehicle.log_entries.new(public: @vehicle.log_entries_public_by_default)
        @log_entry.assign_attributes(log_entry_params)

        if @log_entry.save
          render status: :created
        else
          render json: ValidationError.new("vehicle_log_entry.create", errors: @log_entry.errors),
            status: :bad_request
        end
      end

      def update
        return if @log_entry.update(log_entry_params)

        render json: ValidationError.new("vehicle_log_entry.update", errors: @log_entry.errors),
          status: :bad_request
      end

      def destroy
        return if @log_entry.destroy

        render json: ValidationError.new("vehicle_log_entry.destroy", errors: @log_entry.errors),
          status: :bad_request
      end

      private def set_vehicle
        @vehicle = current_resource_owner.vehicles.find_by_id_or_serial!(params[:vehicle_id])
      end

      private def set_log_entry
        @log_entry = @vehicle.log_entries.find(params[:id])
        authorize! @log_entry
      end

      private def log_entry_params
        @log_entry_params ||= params.transform_keys(&:underscore)
          .permit(:title, :body, :logged_at, :public)
      end
    end
  end
end
