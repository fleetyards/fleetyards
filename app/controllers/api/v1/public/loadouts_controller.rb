# frozen_string_literal: true

module Api
  module V1
    module Public
      # The loadouts their owners put on the public loadouts page.
      class LoadoutsController < ::Api::PublicBaseController
        include CraftableComponentsConcern

        skip_verify_authorized

        before_action :set_loadout, only: %i[show slots problems]

        after_action -> { pagination_header(:loadouts) }, only: %i[index]

        def index
          normalize_sort_params(loadouts_query_params)
          loadouts_query_params["sorts"] = sorting_params(VehicleLoadout, loadouts_query_params["sorts"])

          @loadouts = listed_loadouts.ransack(loadouts_query_params).result
            .page(page_params)
            .per(per_page(VehicleLoadout))
        end

        def show
        end

        def slots
          @loadout_slots = @loadout.slots
        end

        # What the build in force refuses, which a copy could not keep.
        def problems
          @item_problems = @loadout.item_problems
          @item_names = VehicleLoadout.item_names(@item_problems)
        end

        private def set_loadout
          @loadout = listed_loadouts.find(params[:id])
        end

        private def listed_loadouts
          VehicleLoadout.listed_publicly
            .includes(:user, :loadout_stats, VehicleLoadout::PAINT_PRELOAD, items: :blueprint, model: [:manufacturer, {store_image_attachment: :blob}])
        end

        private def loadouts_query_params
          @loadouts_query_params ||= params.permit(q: [:s, :name_cont, :model_slug_eq, sorts: []]).fetch(:q, {})
        end
      end
    end
  end
end
