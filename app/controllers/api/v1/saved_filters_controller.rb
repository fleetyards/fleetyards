# frozen_string_literal: true

module Api
  module V1
    class SavedFiltersController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: :user_signed_in?,
        only: %i[index]
      before_action -> { doorkeeper_authorize! "hangar", "hangar:write" },
        unless: :user_signed_in?,
        except: %i[index]

      before_action :set_saved_filter, only: %i[update destroy]

      def index
        authorize! with: SavedFilterPolicy

        @saved_filters = authorized_scope(SavedFilter.all, with: SavedFilterPolicy)
        @saved_filters = @saved_filters.where(path: SavedFilter.normalize_path(params[:path])) if params[:path].present?
        @saved_filters = @saved_filters.order(:path, :name)
      end

      def create
        @saved_filter = current_resource_owner.saved_filters.new(saved_filter_params)

        authorize! @saved_filter, with: SavedFilterPolicy

        if saved_without_a_name_clash { @saved_filter.save }
          render :show, status: :created
        else
          render json: ValidationError.new("saved_filters.create", errors: @saved_filter.errors), status: :bad_request
        end
      end

      def update
        if saved_without_a_name_clash { @saved_filter.update(saved_filter_update_params) }
          render :show
        else
          render json: ValidationError.new("saved_filters.update", errors: @saved_filter.errors), status: :bad_request
        end
      end

      def destroy
        @saved_filter.destroy!

        render json: {success: true}
      end

      # Two requests can both pass the uniqueness validation, and then only the
      # database index notices.
      private def saved_without_a_name_clash
        yield
      rescue ActiveRecord::RecordNotUnique
        @saved_filter.errors.add(:name, :taken)
        false
      end

      private def set_saved_filter
        @saved_filter = authorized_scope(SavedFilter.all, with: SavedFilterPolicy).find(params[:id])

        authorize! @saved_filter, to: :show?, with: SavedFilterPolicy
      end

      private def saved_filter_params
        params.permit(:path, :name, :query)
      end

      private def saved_filter_update_params
        params.permit(:name, :query)
      end
    end
  end
end
