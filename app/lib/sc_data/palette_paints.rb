# frozen_string_literal: true

module ScData
  # Which of our paints each palette of a ship's textured export stands for.
  #
  # A palette names no paint of ours. It reaches one through the game's paint
  # item -- listed with the palette, or else carrying the palette's name -- and
  # the paint that item is linked to. That link is made once per paint name, on
  # the base ship, so the variants' paints are found by the same name.
  #
  # A palette no paint stands for may be a variant's own colours: the Gladius
  # Valiant is the Gladius in `paint_gladius_valiant`, the item in its paint
  # slot. Its paints are the base ship's palettes too, since its holos are the
  # base ship's.
  class PalettePaints
    # `palettes` is the export's `paints`: slug => entry.
    def initialize(model, palettes)
      @model = model
      @palettes = palettes
      @own = palettes.transform_values { |entry| paints_for(model, entry) }
      @dresses = !wears_livery?(model)
      unmatched = palettes.filter_map { |slug, entry| entry if @own[slug].empty? }
      @liveried = @dresses ? liveried_variants(model, unmatched) : []
    end

    # The ship's paints and its liveried variants' that the palette stands for.
    def paints(slug)
      entry = @palettes.fetch(slug)

      @own.fetch(slug) + @liveried.flat_map { |variant| paints_for(variant, entry) }
    end

    # The variants whose own colours the palette is.
    def liveries(slug)
      @dresses ? liveried_variants(@model, [@palettes.fetch(slug)]) : []
    end

    private def paints_for(model, entry)
      components = paint_components(entry)
      return [] if components.empty?

      linked = ModelPaint.where(component_id: components.map(&:id))
      names = linked.pluck(:name).map { |paint_name| PaintComponentMatcher.normalize(paint_name) }

      model.paints.to_a.select do |paint|
        components.any? { |component| component.id == paint.component_id } ||
          names.include?(PaintComponentMatcher.normalize(paint.name))
      end
    end

    # A ship whose own paint slot holds an item is itself a variant in a
    # livery, and its `variants` are its siblings: it dresses none of them.
    private def wears_livery?(model)
      Hardpoint.paints_category.where(parent: model).where.not(component_id: nil).exists?
    end

    private def liveried_variants(model, entries)
      items = entries.flat_map { |entry| Array(entry["items"]) }.select(&:present?)
      return [] if items.empty?

      liveried = Hardpoint.paints_category
        .where(parent_type: "Model")
        .joins(:component)
        .where(components: {sc_key: items})
        .select(:parent_id)

      model.variants.where(id: liveried).to_a
    end

    private def paint_components(entry)
      scope = Component.where(category: "paints")
      items = Array(entry["items"]).select(&:present?)

      if items.any?
        scope.where(sc_key: items).to_a
      elsif entry["name"].present?
        scope.where(name: entry["name"]).to_a
      else
        []
      end
    end
  end
end
