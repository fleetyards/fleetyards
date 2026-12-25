# frozen_string_literal: true

module Admin
  module Api
    module V1
      # Ships the game files describe that Fleetyards has no model for.
      #
      # The rows are written by the sc_data load, never by hand, so there is no
      # create, update or destroy here -- only listing them and deciding.
      class ScDataUnlistedModelsController < ::Admin::Api::BaseController
        before_action :set_entry, only: %i[ignore create_model mark_as_paint mark_as_loadout link reset]
        before_action :set_entries, only: %i[ignore_bulk mark_as_paint_bulk reset_bulk]

        def index
          authorize! with: ::Admin::ScDataUnlistedModelPolicy

          normalize_sort_params(query_params)
          query_params["sorts"] = sorting_params(ScDataUnlistedModel, query_params[:sorts])

          # Undecided by default, because that is the working list. An explicit
          # `decision` filter is what reaches the ones already dealt with.
          scope = ScDataUnlistedModel.includes(:model, base_model: :paints)
          scope = scope.undecided if query_params[:decision_eq].blank? && query_params[:decision_null].blank?

          @q = authorized_scope(scope).ransack(query_params)

          @sc_data_unlisted_models = @q.result
            .page(page_params)
            .per(per_page(ScDataUnlistedModel))
        end

        # Nothing the catalogue should carry, for whatever reason -- an NPC copy
        # the marker filter missed, a prop, a template, or a ship that simply
        # does not belong in it. The reason is the admin's; this only records
        # that one was reached, so the next load does not raise the entry again.
        def ignore
          @sc_data_unlisted_model.decide!("ignored")
        end

        # It belongs on an existing model as a livery rather than as a model of
        # its own. Records the decision only -- a paint needs a name and artwork
        # an admin supplies, which is what the paints import already handles.
        def mark_as_paint
          @sc_data_unlisted_model.mark_as_paint!
        end

        # A ship the catalogue has, with other parts fitted. The load writes the
        # loadout, so it is run again for the choice to show.
        def mark_as_loadout
          @sc_data_unlisted_model.mark_as_loadout!(Model.find(params[:model_id]), params[:name])
          Loaders::ScData::SystemLoadoutsJob.perform_async
        rescue ArgumentError => e
          @sc_data_unlisted_model.errors.add(:base, e.message)

          render_loadout_error
        rescue ActiveRecord::RecordInvalid
          render_loadout_error
        end

        # Already in the catalogue, under an identifier the game files spell
        # differently. The detected match is only a suggestion -- the admin says
        # which ship it is, because the export never gives enough to be sure.
        def link
          target = Model.find(params[:model_id])
          Loaders::ScData::ModelJob.perform_async(target.id) if @sc_data_unlisted_model.link_to_model!(target)
        rescue ArgumentError => e
          @sc_data_unlisted_model.errors.add(:base, e.message)

          render json: ValidationError.new(
            "sc_data_unlisted_model.link", errors: @sc_data_unlisted_model.errors
          ), status: :bad_request
        end

        def create_model
          created = @sc_data_unlisted_model.create_model!
          Loaders::ScData::ModelJob.perform_async(created.id)
        rescue ArgumentError => e
          # Put on the record rather than raised as a bare hash: `ValidationError`
          # reads `errors` off whatever it is given, so the two failure paths
          # below produce the same shape in the payload.
          @sc_data_unlisted_model.errors.add(:base, e.message)

          render json: ValidationError.new(
            "sc_data_unlisted_model.create_model", errors: @sc_data_unlisted_model.errors
          ), status: :bad_request
        rescue ActiveRecord::RecordInvalid => e
          render json: ValidationError.new(
            "sc_data_unlisted_model.create_model", errors: e.record.errors
          ), status: :bad_request
        end

        # For a decision made in error. The model a `create_model` left behind
        # stays: deleting a ship is its own action, and a hangar entry may
        # already point at it.
        def reset
          loadout = @sc_data_unlisted_model.decision == "loadout"
          released = @sc_data_unlisted_model.reset!
          Loaders::ScData::ModelJob.perform_async(released.id) if released
          Loaders::ScData::SystemLoadoutsJob.perform_async if loadout
        end

        # A patch's entries are mostly one decision repeated -- the marker filter
        # misses a handful of NPC copies every build -- so the three decisions
        # that need nothing but the entry itself can be made for a selection at
        # once. `link` and `create_model` stay per row: each needs a target the
        # admin picks, and each can fail on its own.
        def ignore_bulk
          decide_selection("ignored")
        end

        def mark_as_paint_bulk
          decide_selection("paint")
        end

        def reset_bulk
          loadouts = @sc_data_unlisted_models.loadouts.exists?
          released = ScDataUnlistedModel.transaction do
            @sc_data_unlisted_models.find_each.filter_map(&:reset!)
          end
          released.each { |model| Loaders::ScData::ModelJob.perform_async(model.id) }
          Loaders::ScData::SystemLoadoutsJob.perform_async if loadouts

          head :no_content
        end

        private def render_loadout_error
          render json: ValidationError.new(
            "sc_data_unlisted_model.mark_as_loadout", errors: @sc_data_unlisted_model.errors
          ), status: :bad_request
        end

        private def decide_selection(decision)
          ScDataUnlistedModel.transaction do
            @sc_data_unlisted_models.find_each { |entry| entry.decide!(decision) }
          end

          head :no_content
        end

        private def set_entries
          authorize! with: ::Admin::ScDataUnlistedModelPolicy

          @sc_data_unlisted_models = ScDataUnlistedModel.where(id: params[:ids])
        end

        private def set_entry
          @sc_data_unlisted_model = ScDataUnlistedModel.find(params[:id])

          authorize! @sc_data_unlisted_model, with: ::Admin::ScDataUnlistedModelPolicy
        end

        private def query_params
          @query_params ||= params.permit(q: [
            :s, :sorts, :identifier_cont, :name_cont, :comparison_eq, :decision_eq,
            :decision_null, :manufacturer_code_eq
          ]).fetch(:q, {})
        end
      end
    end
  end
end
