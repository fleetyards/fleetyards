# frozen_string_literal: true

module Markers
  # The location a marker is shown at: the one it was saved near, else the planet
  # or moon it stands on, else its system. The overlay only keeps the names the
  # game showed, "Levski · Nyx I", which may be in the player's language.
  class Place
    SEPARATOR = " · "

    def initialize(near:, position:)
      @names = near.to_s.split(SEPARATOR).map(&:strip).compact_blank
      @position = position
    end

    def location
      around = by_key(@position["body"]) || by_key("#{@position["system"].capitalize}SolarSystem")
      return if around.nil?

      @names.each_with_index do |name, index|
        found = resolver.resolve({id: nil, display_name: name, hierarchy: path(@names.drop(index + 1), around)}).location
        # A place of the same name on another planet is not it.
        return found if found && found != around && found.ancestors.include?(around)
      end

      around
    end

    private def by_key(key)
      resolver.resolve({id: key, display_name: nil}).location if key.present?
    end

    # From the outside in.
    private def path(names, around)
      [{id: nil, display_name: around.name}, *names.reverse.map { |name| {id: nil, display_name: name} }]
    end

    private def resolver
      @resolver ||= GameSync::LocationResolver.new
    end
  end
end
