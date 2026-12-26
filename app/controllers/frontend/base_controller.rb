# frozen_string_literal: true

module Frontend
  class BaseController < ApplicationController
    before_action :check_short_domain
    before_action :add_flash_messages_to_prefetch
    before_action :add_features_to_prefetch

    include PrefetchHelper
    include OgImageMeta

    def index
      route = request.fullpath.split("?").first.sub(%r{^/}, "").tr("/", "_")
      route = "home" if route.blank?

      @title = I18n.t("title.frontend.#{route}") if I18n.exists?("title.frontend.#{route}")

      render_frontend
    end

    def confirm
      @title = I18n.t("title.frontend.confirm")

      render_frontend
    end

    def password
      @title = I18n.t("title.frontend.password_change")

      render_frontend
    end

    # The tool opens on an example plaque, so a shared link previews as that
    # example; a plaque made in the tool exists only in the maker's browser.
    def plaque_tool
      @title = I18n.t("title.frontend.tools_plaque")
      @description = I18n.t("meta.plaque_tool.description")
      use_og_image("images/og/plaque-tool.jpg", alt: I18n.t("title.frontend.tools_plaque_image"))
      @twitter_card = "summary_large_image"

      render_frontend
    end

    def enlist
      @title = I18n.t("title.frontend.enlist")
      @description = I18n.t("meta.enlist.description")

      render_frontend
    end

    def overlay
      @title = I18n.t("title.frontend.overlay")
      @description = I18n.t("meta.overlay.description")

      render_frontend
    end

    def model
      @model = model_record.first
      return if redirect_to_canonical_slug(@model)

      if @model.present?
        @title = "#{@model.name} - #{@model.manufacturer.name}"
        @description = @model.description
        @og_type = "article"
        use_og_image(@model.display_image, alt: @model.name)
        add_to_prefetch(:model, @model.to_json)
      end

      render_frontend
    end

    def component
      @component = Component.find_by(slug: params[:slug].to_s.downcase)

      if @component.present?
        @title = [@component.name, @component.manufacturer&.name].compact.join(" - ")
        @description = @component.description
        @og_type = "article"
      end

      render_frontend
    end

    def commodity
      @commodity = Commodity.find_by(slug: params[:slug].to_s.downcase)

      if @commodity.present?
        @title = @commodity.name
        @description = @commodity.description
        @og_type = "article"
        use_og_image(@commodity.store_image, alt: @commodity.name)
      end

      render_frontend
    end

    # The rule the API's detail endpoint applies, so a hidden variant does not
    # get a card for a page that 404s.
    def equipment
      @equipment = Equipment.visible(false).includes(Equipment.facts_preload).find_by(slug: params[:slug].to_s.downcase)

      if @equipment.present?
        @title = [@equipment.name, @equipment.manufacturer&.name].compact.join(" - ")
        @description = @equipment.description
        @og_type = "article"
      end

      render_frontend
    end

    # The values the files state are filled in, and the run-time spans the
    # game fills in are stripped to a bracketed name rather than passed
    # through: a card title is plain text, and `~mission(TargetName)` in a link
    # preview reads as a bug rather than as the template it is.
    def mission
      @mission = GameMission.find_by(slug: params[:slug].to_s.downcase)

      if @mission.present?
        values = @mission.placeholder_values
        @title = [::GameMission.plain_text(@mission.name, values), @mission.org_name].compact_blank.join(" - ")
        @description = ::GameMission.plain_text(@mission.description, values)
        @og_type = "article"
      end

      render_frontend
    end

    def faction
      @faction = Faction.find_by(slug: params[:slug].to_s.downcase)

      if @faction.present?
        @title = @faction.name
        @description = @faction.description
        @og_type = "article"
      end

      render_frontend
    end

    def ore
      @ore = Ore.find_by(slug: params[:slug].to_s.downcase)

      if @ore.present?
        @title = @ore.name
        @og_type = "article"
      end

      render_frontend
    end

    def location
      @location = Location.find_by(slug: params[:slug].to_s.downcase)

      if @location.present?
        # The parent tells apart the places that share a name, and the card
        # is where that matters most -- a link to "Outpost 54" says nothing.
        @title = [@location.name, @location.parent&.name].compact_blank.join(" - ")
        @description = @location.description
        @og_type = "article"
      end

      render_frontend
    end

    def shop
      @shop = Shop.includes(:location).find_by(slug: params[:slug].to_s.downcase)

      if @shop.present?
        @title = [@shop.name, @shop.location.name].join(" - ")
        @og_type = "article"
      end

      render_frontend
    end

    def model_images
      @model = model_record.first
      return if redirect_to_canonical_slug(@model)

      if @model.present?
        @title = I18n.t("title.frontend.ship_images", model: @model.name)
        @description = I18n.t("meta.ship_images.description", model: @model.name)
        @og_type = "article"
        use_og_image(@model.random_image&.file || @model.display_image, alt: @model.name)
      end

      render_frontend
    end

    def model_videos
      @model = model_record.first
      return if redirect_to_canonical_slug(@model)

      if @model.present?
        @title = I18n.t("title.frontend.ship_videos", model: @model.name)
        @description = I18n.t("meta.ship_videos.description", model: @model.name)
        @og_type = "article"
        use_og_image(@model.random_image&.file || @model.display_image, alt: @model.name)
      end

      render_frontend
    end

    def compare_models
      slugs = compared_model_slugs
      @models = Model.where(slug: slugs).or(Model.where(legacy_slug: slugs)).order(name: :asc).limit(8).all
      @title = I18n.t("title.frontend.compare_ships")
      @description = I18n.t("meta.compare_ships.description.default")
      @og_type = "article"
      if @models.present?
        @description = I18n.t(
          "meta.compare_ships.description.vs",
          models: @models.map(&:name).join(" vs. ")
        )
        use_og_image(compare_image(@models), alt: @models.map(&:name).join(" vs. "))
      end

      render_frontend
    end

    def compare_components
      slugs = (params.permit(components: [])[:components] || []).map(&:downcase)
      render_catalogue_compare(
        Component.where(slug: slugs), kind: "components",
        title: I18n.t("title.frontend.compare_components"),
        default: I18n.t("meta.compare_components.description.default"),
        vs: ->(items) { I18n.t("meta.compare_components.description.vs", items:) }
      )
    end

    def compare_equipment
      slugs = (params.permit(equipment: [])[:equipment] || []).map(&:downcase)
      render_catalogue_compare(
        Equipment.where(slug: slugs), kind: "equipment",
        title: I18n.t("title.frontend.compare_equipment"),
        default: I18n.t("meta.compare_equipment.description.default"),
        vs: ->(items) { I18n.t("meta.compare_equipment.description.vs", items:) }
      )
    end

    def compare_builds
      @title = I18n.t("title.frontend.compare_builds")
      @description = I18n.t("meta.compare_builds.description")

      render_frontend
    end

    def manifest
      respond_to do |format|
        format.json do
          render "frontend/manifest", status: :ok, layout: false
        end
        format.all do
          redirect_to "/404"
        end
      end
    end

    private def add_flash_messages_to_prefetch
      messages = []

      if flash[:alert].present?
        messages << {
          type: "alert",
          text: flash[:alert]
        }
      end
      if flash[:error].present?
        messages << {
          type: "alert",
          text: flash[:error]
        }
      end
      if flash[:warning].present?
        messages << {
          type: "warning",
          text: flash[:warning]
        }
      end
      if flash[:notice].present?
        messages << {
          type: "info",
          text: flash[:notice]
        }
      end
      if flash[:success].present?
        messages << {
          type: "success",
          text: flash[:success]
        }
      end

      return if messages.blank?

      add_to_prefetch(:notifications, messages.to_json)
    end

    # Seeds the same query as GET /api/v1/features, so it answers the same
    # question: the viewer's own flags. A fleet's flags ride on that fleet's
    # payload; folding them in here showed one fleet's features on every other
    # fleet's pages until the first refetch.
    def add_features_to_prefetch
      features = Flipper.features.filter_map do |feature|
        Flipper.enabled?(feature.name, current_user) ? feature.to_s : nil
      end

      return if features.blank?

      add_to_prefetch(:features, features.to_json)
    end

    private def render_frontend
      respond_to do |format|
        format.html do
          response.headers["Cache-Control"] = "no-cache, no-store, must-revalidate"
          response.headers["Pragma"] = "no-cache"
          response.headers["Expires"] = "0"
          render "frontend/index", status: :ok
        end
        format.all do
          redirect_to "/404"
        end
      end
    end

    private def compare_image(records, kind: "models")
      return if records.blank?
      return CompareImage.image_of(records.first) if records.size == 1

      CompareImage.for(records, kind:)&.image
    end

    private def render_catalogue_compare(scope, kind:, title:, default:, vs:)
      records = scope.with_name_source.order(scope.klass.name_sql.asc).limit(CompareImage::MAX_SHARE_MODELS).to_a
      @title = title
      @description = default
      @og_type = "article"
      if records.present?
        names = records.map(&:name).join(" vs. ")
        @description = vs.call(names)
        use_og_image(compare_image(records, kind:), alt: names)
      end

      render_frontend
    end

    private def compare_params
      @compare_params ||= params.permit(models: [])
    end

    # A column can name a loadout of its ship, as `slug:loadout`.
    private def compared_model_slugs
      (compare_params[:models] || []).filter_map { |key| key.downcase.split(":").first }.uniq
    end

    private def model_record(slug = params[:slug])
      slug = (slug || "").downcase
      Model.where(slug:).or(Model.where(legacy_slug: slug))
    end

    private def redirect_to_canonical_slug(model)
      return false if model.blank?

      model = ModularHull.successor(model) || model
      return false if model.slug == params[:slug]&.downcase

      redirect_to url_for(slug: model.slug), status: :moved_permanently
      true
    end

    private def check_short_domain
      return if Rails.configuration.app.short_domain.blank? || request.host != Rails.configuration.app.short_domain

      redirect_to frontend_root_url, allow_other_host: true
    end
  end
end
