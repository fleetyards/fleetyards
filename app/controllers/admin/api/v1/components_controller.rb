# frozen_string_literal: true

module Admin
  module Api
    module V1
      class ComponentsController < ::Admin::Api::BaseController
        before_action :set_component, only: %i[show update destroy sync_views]

        def index
          authorize! with: ::Admin::ComponentPolicy

          normalize_sort_params(component_query_params)
          component_query_params["sorts"] = sorting_params(Component, component_query_params[:sorts])

          # The build we are on unless asked for everything: a PTU's leftovers
          # and other retired rows would otherwise crowd the list. Asking for
          # everything takes the fallback join, which also reaches a component an
          # admin created by hand that no load has described yet.
          @q = authorized_scope(Component.with_facts(current_version))
            .includes(:manufacturer, :item_prices)
            .with_attached_store_image.with_attached_angled_view
            .ransack(component_query_params.except(:current_version))

          @components = @q.result
            .page(page_params)
            .per(per_page(Component))
        end

        def show
        end

        def create
          @component = Component.new(component_params)

          authorize! @component, with: ::Admin::ComponentPolicy

          return if @component.save

          render json: ValidationError.new("component.create", errors: @component.errors), status: :bad_request
        end

        def update
          return if @component.update_with_facts(component_params.merge(author_id: current_user.id))

          render json: ValidationError.new("component.update", errors: @component.errors), status: :bad_request
        end

        def destroy
          return if @component.destroy

          render json: ValidationError.new("component.destroy", errors: @component.errors), status: :bad_request
        end

        # Declared in the schema and reached by a generated client, so it
        # answers 401/403 like the rest of the resource rather than handing the
        # list to any signed-in admin.
        #
        # Read through the same facts join as the list, so every category the
        # filter can match is offered -- including those of retired and
        # hand-made components, which the current build does not describe.
        def category_filters
          authorize! with: ::Admin::ComponentPolicy

          category = Component.fact_sql(:category)
          @filters = Component.category_filters(
            authorized_scope(Component.with_facts(false), with: ::Admin::ComponentPolicy)
              .where.not(category => nil).distinct.order(category).pluck(category)
          )

          render "api/shared/filters"
        end

        def sync_views
          ::ScData::ItemViewsImportJob.perform_async("Component", @component.id)

          render json: {message: "Jobs enqueued"}, status: :ok
        end

        private def set_component
          @component = Component.find(params[:id])

          authorize! @component, with: ::Admin::ComponentPolicy
        end

        private def component_params
          @component_params ||= params.permit(
            :name, :category, :component_type, :component_sub_type,
            :size, :grade, :item_class, :manufacturer_id,
            :description, :hidden, :store_image, :sc_key, :sc_ref,
            :holo_hull, *ItemViews::ATTACHMENT_NAMES
          )
        end

        private def current_version
          component_query_params.fetch(:current_version, true)
        end

        private def component_query_params
          @component_query_params ||= params.permit(q: [
            :name_cont, :name_eq, :id_eq, :store_image_blank, :buy_price_gteq,
            :buy_price_lteq, :sell_price_gteq, :sell_price_lteq, :s, :sorts, :current_version,
            sorts: [], name_in: [], id_in: [], category_in: [], manufacturer_id_in: []
          ]).fetch(:q, {})
        end
      end
    end
  end
end
