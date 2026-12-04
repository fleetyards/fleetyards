# frozen_string_literal: true

module GameSync
  # The most specific place in a game location hierarchy that Fleetyards knows.
  # The game identifies places by its own ids, which are tried against the
  # starmap record GUIDs and keys first; the display name is the fallback, told
  # apart by the names further up the hierarchy where several places share it.
  class LocationResolver
    Result = Data.define(:location, :unmatched)

    def initialize(scope: Location.current_version(true, ScData::Source.find("live") || ScData::Source.current))
      @scope = scope
    end

    # `place` is `{id:, display_name:, hierarchy: [{id:, display_name:}, ...]}`,
    # the hierarchy ordered from the system down.
    def resolve(place)
      nodes = nodes_for(place)
      names = nodes.filter_map { |node| node[:display_name].presence&.downcase }

      nodes.each_with_index do |node, index|
        location = by_id(node[:id]) || by_name(node[:display_name], names)

        return Result.new(location:, unmatched: nodes.first(index)) if location
      end

      Result.new(location: nil, unmatched: nodes)
    end

    # Most specific first. The place itself usually closes its own hierarchy.
    private def nodes_for(place)
      return [] if place.blank?

      hierarchy = Array.wrap(place[:hierarchy]).map { |node| node.to_h.symbolize_keys.slice(:id, :display_name) }
      leaf = place.to_h.symbolize_keys.slice(:id, :display_name)

      [leaf, *hierarchy.reverse]
        .reject { |node| node[:id].blank? && node[:display_name].blank? }
        .uniq { |node| node[:id].presence || node[:display_name] }
    end

    private def by_id(id)
      return if id.blank?

      @scope.where("sc_refs && ARRAY[?]::text[]", [id.to_s]).first ||
        @scope.find_by("lower(sc_key) = ?", id.to_s.downcase)
    end

    private def by_name(name, hierarchy_names)
      return if name.blank?

      candidates = @scope.where("lower(name) = ?", name.downcase).to_a
      return candidates.first if candidates.one?

      under_named_parent = candidates.select do |candidate|
        candidate.ancestors.any? { |ancestor| hierarchy_names.include?(ancestor.name.to_s.downcase) }
      end

      under_named_parent.first if under_named_parent.one?
    end
  end
end
