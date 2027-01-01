# frozen_string_literal: true

module Api
  module V1
    class ModelsController < ::Api::BaseController
      # Module, port, part, the part's own port: deeper than any module nests.
      MODULE_PORT_DEPTH = 4

      include WillItFitConcern
      include ViteRails::TagHelpers
      include ModelCargoFiltersConcern
      include CraftableComponentsConcern

      skip_verify_authorized

      before_action :authenticate_user!, only: []
      after_action -> { pagination_header(:images) }, only: [:images]
      after_action -> { pagination_header(:videos) }, only: [:videos]

      rescue_from ActiveRecord::RecordNotFound do |_exception|
        not_found(I18n.t("messages.record_not_found.model", slug: params[:slug]))
      end

      def index
        @q = index_scope

        @models = result_with_pagination(@q.result, per_page(Model))
      end

      def with_docks
        model_query_params[:with_dock] = true

        @q = index_scope

        @models = result_with_pagination(@q.result, per_page(Model))

        render "api/v1/models/index"
      end

      def fleetchart
        @q = index_scope

        @models = @q.result
          .sort_by { |model| [-model.length, model.name] }
      end

      # Just the ship views, looked up by slug, for a fleetchart to fetch when it
      # is opened.
      #
      # The views are about half the bytes of a model in a list, and every ships
      # list and hangar page carries them today for a chart most visitors never
      # open. The layout numbers stay in the list, being scalars.
      #
      # Not narrowed to visible and active models: a hangar may hold a ship the
      # catalogue hides, and the caller already has the row it is asking about.
      def fleetchart_views
        slugs = Array(model_views_params).first(Model.max_per_page)

        @models = Model.where(slug: slugs).includes(Model.fleetchart_view_preloads)
      end

      def slugs
        render json: Model.order(slug: :asc).all.pluck(:slug)
      end

      def production_states
        @production_states = Model.production_status_filters
      end

      def classifications
        @classifications = Model.classification_filters
      end

      def focus
        @focus = Model.focus_filters
      end

      def sizes
        @sizes = Model.size_filters
      end

      def dock_sizes
        @dock_sizes = Model.dock_size_filters
      end

      def filters
        @filters ||= begin
          filters = []
          filters << Manufacturer.model_filters
          filters << Model.production_status_filters
          filters << Model.classification_filters
          filters << Model.focus_filters
          filters << Model.size_filters
          filters.flatten
            .sort_by { |filter| [filter.category, filter.label] }
        end
      end

      def cargo_options
        apply_model_sorts

        @q = Model.visible
          .active
          .where("#{Model.hull_cargo_sql} > 0")
          .ransack(model_query_params)

        @models = @q.result
          .page(page_params)
          .per(per_page(Model))
      end

      # Armor and shields for the whole catalogue in one light response, for a
      # client that weighs a loadout against every ship at once.
      def defenses
        @defenses = ModelDefenses.call
      end

      def latest
        @models = Model.visible.includes(:manufacturer, :loadout_stats, {item_prices: ItemPrice::SHOP_LINK}, model_loaners: :loaner_model)
          .active
          .order(last_updated_at: :desc, name: :asc)
          .limit(9)
      end

      def embed
        @models = Model.visible.active.includes(:manufacturer, :loadout_stats, {item_prices: ItemPrice::SHOP_LINK}, model_loaners: :loaner_model)
          .where(slug: params[:models]).or(Model.where(legacy_slug: params[:models]))
          .order(name: :asc).all
      end

      def updated
        if updated_range.present?
          scope = Model.visible.active.includes(:manufacturer, :loadout_stats, {item_prices: ItemPrice::SHOP_LINK}, model_loaners: :loaner_model).where(updated_at: updated_range)
          @models = scope.order(updated_at: :desc, name: :asc)
        else
          render json: [], status: :not_modified
        end
      end

      def show
        @model = find_model_by_slug!(:manufacturer, :item_prices, :docks, {model_loaners: :loaner_model})
      end

      def hardpoints
        model = find_model_by_slug!
        return if performed?

        scope = model.hardpoints.in_build.includes(Hardpoint::RENDERED)

        scope = scope.where(source: params[:source]) if params[:source].present?

        @hardpoints = HardpointTree.attach(scope.to_a)

        render "api/v1/models/hardpoints"
      end

      def loadout_slots
        model = find_model_by_slug!
        return if performed?

        @loadout_slots = LoadoutSlots.new(model)
      end

      def loadout_preview
        @model = find_model_by_slug!(:hardpoint_transforms_record, *Model::LOADOUT_PREVIEW_ATTACHMENT_NAMES.map { |name| {"#{name}_attachment": :blob} })
        return if performed?

        # A pose without its own hull and ports is shown flying.
        @states = @model.loadout_states
        @state = @states.include?(params[:state]) ? params[:state] : "flight"
        @hull = @model.loadout_hull(@state)
        @textured_hull = @model.loadout_textured_hull(@state)
        transforms = @model.loadout_transforms(@state)

        @ports = transforms&.fetch("ports", nil) || []
        @servicing_areas = @model.holo_servicing_areas(@state)
        @cargo_grids = transforms&.fetch("cargo_grids", nil) || []
        @doors = @model.loadout_doors(@state)&.fetch("doors", nil) || []

        # The parts the preview draws itself: those the hull leaves out, a part
        # the export never draws among them, unless the holo of the part they
        # belong to has them or their place is unknown.
        default_items = @ports
          .select { |port| (port["stripped"] || port["geometry"] == false) && !port["inParentHolo"] && port["helper"] != false }
          .filter_map { |port| port["defaultItem"] }
          .uniq
        @item_holos = Component.where(sc_key: default_items).joins(:holo_attachment).with_attached_holo.with_attached_holo_textured

        @module_hulls = module_hulls(@model, @ports)

        # The items a hull keeps, the ship's and its modules', named for the
        # viewer: they have no slot in the loadout to name them.
        hull_ports = @ports + @module_hulls.flat_map { |component| component.hardpoint_transforms&.fetch("ports", nil) || [] }
        built_ins = hull_ports.filter_map { |port| port["defaultItem"] if port["hullNode"] && port["editable"] == false }.uniq
        @built_in_items = Component.where(sc_key: built_ins).index_by(&:sc_key)
      end

      def positions
        model = find_model_by_slug!
        return if performed?

        @positions = model.model_positions.in_build.ordered
      end

      def images
        model = find_model_by_slug!
        return if performed?

        @images = model.images
          .enabled
          .order("images.created_at desc")
          .page(page_params)
          .per(per_page(Image))
      end

      def videos
        model = find_model_by_slug!
        return if performed?

        @videos = model.videos
          .order("videos.created_at desc")
          .page(page_params)
          .per(per_page(Video))
      end

      def variants
        model = find_model_by_slug!
        return if performed?

        scope = model.variants.includes(:manufacturer, :loadout_stats, {item_prices: ItemPrice::SHOP_LINK}, model_loaners: :loaner_model).visible.active
        apply_model_sorts

        @q = scope.ransack(model_query_params)

        @models = @q.result
          .page(page_params)
          .per(per_page(Model))

        render "api/v1/models/index"
      end

      def loaners
        model = find_model_by_slug!
        return if performed?

        scope = model.loaners.includes(:manufacturer, :loadout_stats, {item_prices: ItemPrice::SHOP_LINK}, model_loaners: :loaner_model).visible.active

        apply_model_sorts

        @q = scope.ransack(model_query_params)

        @models = @q.result
          .page(page_params)
          .per(per_page(Model))

        render "api/v1/models/index"
      end

      def modules
        model = find_model_by_slug!
        return if performed?

        # `in_build` alongside the curation filters: a module only another
        # build describes is not part of this ship here, even though its row is
        # shared by every source.
        @model_modules = model.modules
          .in_build
          .visible
          .active
          .or(model.modules.where(id: owned_module_ids))
          .order(name: :asc)
          .page(page_params)
          .per(per_page(ModelModule))

        @module_slots = model.module_hardpoints
          .where(model_module_id: @model_modules.map(&:id))
          .pluck(:model_module_id, :slot)
          .to_h
        @stock_module_ids = ModuleHardpoint.stock_modules(model).values
        ModelModule.preload_cargo_grid_exports(@model_modules.to_a)
        # A module is a part in the game files: its holo and its render are
        # that part's.
        module_keys = @model_modules.filter_map { |model_module| model_module.sc_key&.downcase }
        @module_parts = Component.where("LOWER(sc_key) IN (?)", module_keys.presence || [""])
          .with_attached_holo.with_attached_holo_textured.with_attached_angled_view
          .index_by { |component| component.sc_key.downcase }
        @craftable_module_component_ids = module_component_ids(@model_modules) & craftable_component_ids
      end

      # The body kits each of the ship's slots takes, the one it comes with
      # first. A body kit fits a module slot like a module does; what sets the
      # slot apart is that body kits are what fits it.
      def bodykits
        model = find_model_by_slug!
        return if performed?

        provided = LoadoutSlots.ship_tags_for(model)
        candidates = {}

        @bodykits = model.hardpoints.game_files.in_build
          .includes(LoadoutSlots::FACTS_PRELOAD)
          .select { |slot| Array(slot.facts.types).include?("Module") }
          .sort_by(&:sc_name)
          .flat_map do |slot|
            LoadoutSlots.options(slot, candidates, provided:)
              .select { |component| component.category == "bodykit" }
              .sort_by { |component| [(component.id == slot.facts.component&.id) ? 0 : 1, component.name] }
              .map { |component| [slot, component] }
          end
      end

      def module_packages
        model = find_model_by_slug!
        return if performed?

        @module_packages = model.module_packages
          .visible
          .active
          .includes(:model_modules)
          .order(name: :asc)
          .page(page_params)
          .per(per_page(ModelModule))
        ModelModule.preload_cargo_grid_exports(@module_packages.flat_map(&:model_modules))
      end

      def upgrades
        model = find_model_by_slug!
        return if performed?

        @model_upgrades = model.upgrades
          .visible
          .active
          .order(name: :asc)
      end

      def paints
        model = find_model_by_slug!
        return if performed?

        @paints = model.paints
          .visible
          .active
          .includes(*ModelPaint.attachment_preloads)
          .order(name: :asc)
      end

      def sales
        @model = find_model_by_slug!
        return if performed?

        @sales = @model.sales.recent_first
      end

      # Additions per month, not the standing total: the rollup counts when a
      # wishlist entry was created, so a steadily wanted ship draws a flat line.
      def wishlist_history
        model = find_model_by_slug!
        return if performed?

        wishlist_history = Rollup
          .where(
            name: MetricsJob::ROLLUP_WISHLIST_BY_MODEL,
            interval: "month",
            dimensions: {model_id: model.id}
          )
          .where("time > ?", 1.year.ago)
          .order(:time)
          .map do |entry|
            {
              label: I18n.l(entry.time.to_date, format: :month_year_short),
              count: entry.value.to_i,
              tooltip: I18n.l(entry.time.to_date, format: :month_year)
            }
          end

        render json: wishlist_history.to_json
      end

      # What each patch changed about this ship, newest first. The builds these
      # were derived from are pruned after three patches; the log is not.
      def changes
        model = find_model_by_slug!
        return if performed?

        @changes = model.build_changes.newest_first
      end

      # Every recorded pledge price change, oldest first. `from` is null where the
      # ship was first given a price and `to` is null where one was taken away;
      # neither is a price movement, and calling them one would be wrong in
      # opposite directions.
      def price_history
        model = find_model_by_slug!
        return if performed?

        @price_history = model.pledge_price_history
      end

      def store_image
        model = find_model_by_slug(Model.visible.active)
        return if performed?

        model = ModelUpgrade.visible.active.where(slug: params[:slug]).first if model.blank?
        model = Model.new if model.blank?

        image = model.is_a?(Model) ? model.display_image : model.store_image
        if image&.attached?
          redirect_to rails_blob_url(image), allow_other_host: true
        else
          redirect_to vite_asset_url("images/fallback/store_image.jpg"), allow_other_host: true
        end
      end

      def fleetchart_image
        model = find_model_by_slug!(joins: :fleetchart_image_attachment)
        return if performed?

        redirect_to rails_blob_url(model.fleetchart_image), allow_other_host: true
      end

      def snub_crafts
        model = find_model_by_slug!
        return if performed?

        @snub_crafts = model.snub_crafts
          .includes(:loadout_stats)
          .visible
          .active
          .order(name: :asc)
      end

      # Every ship with a structural salvage arm, with the limits of its
      # strongest one.
      def salvage_ships
        @salvagers = SalvageReach.salvagers
        @materials = SalvageReach.materials(@salvagers)
      end

      def salvagers
        @model = find_model_by_slug!
        return if performed?

        @hull_radius = SalvageReach.hull_radius(@model)
        @salvagers = @hull_radius ? SalvageReach.salvagers.reject { |salvager| salvager.model.id == @model.id } : []
      end

      # Every measured hull, smallest first, against this ship's salvage arm.
      # Empty, with no figures, for a ship that has none.
      def salvage_targets
        model = find_model_by_slug!
        return if performed?

        @salvager = SalvageReach.salvager_for(model)
        @targets = if @salvager
          Model.visible.active.where.not(id: model.id).select(:id, :slug, :name, *SalvageReach::DIMENSIONS).filter_map do |target|
            radius = SalvageReach.hull_radius(target)
            [target, radius] if radius
          end.sort_by { |target, radius| [radius, target.name] }
        else
          []
        end
      end

      # The hulls of the modules a slot of the ship takes: the one it comes
      # with, as the stock part of a stripped port, and the ones it is sold.
      private def module_hulls(model, ports)
        keys = ports.filter_map { |port| port["defaultItem"]&.downcase if port["stripped"] }
        keys |= model.modules.filter_map { |model_module| model_module.sc_key&.downcase }
        return [] if keys.empty?

        Component.where("LOWER(sc_key) IN (?)", keys)
          .joins(:holo_hull_attachment).with_attached_holo_hull.with_attached_holo_textured
          .includes(:hardpoint_transforms_record)
          .to_a
      end

      # A module the asker's own ship has stays listed even once the catalogue
      # hides it, or the ship would lose it. Hidden modules stay private to their
      # owners: anyone else's ship finds nothing here.
      private def owned_module_ids
        vehicle_id = scalar_param(:vehicle_id)
        return [] if vehicle_id.blank?

        current_resource_owner&.vehicles&.find_by(id: vehicle_id)&.model_module_ids || []
      end

      # Every part the listed modules' ports hold, all the way down: a module's
      # own ports, the ports inside those, and a fitted part's own ports. One
      # query per level, for the whole page rather than per module.
      private def module_component_ids(model_modules)
        ids = Set.new
        parents = {"ModelModule" => model_modules.map(&:id)}

        MODULE_PORT_DEPTH.times do
          ports = parents.flat_map do |type, parent_ids|
            next [] if parent_ids.empty?

            Hardpoint.in_build.where(parent_type: type, parent_id: parent_ids).pluck(:id, :component_id)
          end
          break if ports.empty?

          component_ids = ports.filter_map(&:last).uniq.reject { |id| ids.include?(id) }
          ids.merge(component_ids)
          parents = {"Hardpoint" => ports.map(&:first), "Component" => component_ids}
        end

        ids
      end

      private def index_scope
        scope = Model.includes(Model.rendered_associations).visible.active

        scope = scope.with_dock if model_query_params.delete("with_dock")
        scope = scope.where("#{Model.max_cargo_sql} >= 0.1") if model_query_params.delete("with_cargo")
        scope = with_cargo_grids(scope) if model_query_params.delete("with_cargo_grids")
        scope = scope.with_textured_holo if ActiveModel::Type::Boolean.new.cast(model_query_params.delete("with_textured_holo"))
        scope = scope.where(id: current_resource_owner.vehicles.purchased.where(loaner: false).select(:model_id)) if model_query_params.delete("in_hangar") && current_resource_owner.present?
        scope = scope.where(id: current_resource_owner.vehicles.visible.wanted.where(loaner: false).select(:model_id)) if ActiveModel::Type::Boolean.new.cast(model_query_params.delete("on_wishlist")) && current_resource_owner.present?
        scope = scope.where(id: Model.plannable_for(current_resource_owner).select(:id)) if model_query_params.delete("plannable")
        scope = container_fit(scope) if container_fit_params.present?
        scope = will_it_fit?(scope) if model_query_params["will_it_fit"].present?

        apply_model_sorts
        read_cargo_as_max_cargo

        scope.ransack(model_query_params)
      end

      # Whole groups of ships share a figure -- every unarmed one has 0 alpha -- and
      # a name is only unique per manufacturer. Without a total order, a page offset
      # repeats and skips ships.
      private def apply_model_sorts
        normalize_sort_params(model_query_params)
        model_query_params["sorts"] = Array(sorting_params(Model, model_query_params["sorts"])) | ["name asc", "id asc"]
      end

      # The catalogue answers for what a ship can carry once fitted, so a
      # Retaliator with an empty hull still counts as a hauler here. The
      # hangar and fleet filters keep the hull figure: a vehicle carries
      # the modules it has, not every one it could take.
      private def read_cargo_as_max_cargo
        %w[gteq lteq].each do |predicate|
          value = model_query_params.delete("cargo_#{predicate}")
          model_query_params["max_cargo_#{predicate}"] = value unless value.nil?
        end

        model_query_params["sorts"] = Array(model_query_params["sorts"]).map do |sort|
          sort.sub(/\Acargo /, "max_cargo ")
        end
      end

      private def find_model_by_slug!(*includes, joins: nil)
        slug = params[:slug].downcase

        scope = Model.visible.active
        scope = scope.includes(*includes) if includes.any?
        scope = scope.joins(joins) if joins
        model = scope
          .where(slug:)
          .or(Model.where(rsi_slug: slug))
          .or(Model.where(legacy_slug: slug))
          .first
        model = retired_model_successor(slug) || model if model.nil? || model.hidden?
        raise ActiveRecord::RecordNotFound if model.nil?

        if model.slug != slug
          redirect_to url_for(slug: model.slug), status: :moved_permanently
          return model
        end

        model
      end

      private def find_model_by_slug(scope)
        slug = params[:slug].downcase

        model = scope
          .where(slug:)
          .or(Model.where(rsi_slug: slug))
          .or(Model.where(legacy_slug: slug))
          .first
        model = retired_model_successor(slug) || model if model.nil? || model.hidden?

        if model.present? && model.slug != slug
          redirect_to url_for(slug: model.slug), status: :moved_permanently
          return nil
        end

        model
      end

      private def retired_model_successor(slug)
        ModularHull.successor(Model.where(hidden: true).where("slug = :slug OR rsi_slug = :slug OR legacy_slug = :slug", slug:).first)
      end

      private def will_it_fit?(scope)
        will_it_fit_scope(scope, will_it_fit_carrier(model_query_params.delete("will_it_fit")&.downcase))
      end

      private def updated_range
        return if updated_params[:from].blank?

        to = updated_params[:to] || Time.zone.now
        [updated_params[:from]...to]
      end

      private def updated_params
        @updated_params ||= params.permit(
          :from, :to
        )
      end

      # `slugIn` rather than a bare list, so the parameter reads the same as the
      # filter the caller just used on the list it is augmenting.
      private def model_views_params
        params.permit(q: [slug_in: []]).dig(:q, :slug_in) || []
      end

      private def model_query_params
        @model_query_params ||= params.permit(
          q: [
            :name_cont, :name_eq, :slug_eq, :description_cont, :name_or_description_cont, :on_sale_eq,
            :ingame_only_eq, :player_ownable_eq, :ccu_target, :has_fleetchart_views, :sold_at_shop,
            :s, :sorts, :length_gteq, :length_lteq, :cargo_gteq, :cargo_lteq, :beam_gteq, :beam_lteq, :height_gteq, :height_lteq,
            :price_gteq, :price_lteq, :pledge_price_gt, :pledge_price_gteq, :pledge_price_lteq, :search_cont,
            :with_dock, :with_cargo, :with_cargo_grids, :with_textured_holo, :in_hangar, :on_wishlist, :plannable, :in_game_eq,
            # A slug, not a list -- permitted as an array it was dropped outright,
            # so this filter never ran even when a request got past validation.
            :will_it_fit, :stealth_eq,
            name_in: [], slug_in: [], manufacturer_in: [], classification_in: [],
            focus_in: [], with_landing_services: [], production_status_in: [], price_in: [], pledge_price_in: [], size_in: [],
            sorts: [], id_not_in: [], id_in: []
          ]
        )[:q].presence || {}
      end
    end
  end
end
