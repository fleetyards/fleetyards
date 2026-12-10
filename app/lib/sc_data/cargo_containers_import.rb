# frozen_string_literal: true

module ScData
  # Takes in which container looks the export renders and the commodities hauled
  # in each, so the renders have a record to go on.
  #
  #   {"containers" => [{"key", "name", "size", "default", "commodities" => ["items_commodities_gold"]}]}
  class CargoContainersImport
    def initialize(store, logger:)
      @store = store
      @logger = logger
    end

    # The records touched, or nil where the build has no mapping yet, which
    # leaves the last one standing.
    def call(source = ::ScData::Source.current)
      mapping = @store.cargo_containers(source.version)
      return if mapping.nil?

      rows = rows_from(mapping)
      raise ArgumentError, "no containers listed" if rows.empty?

      CargoContainer.transaction do
        containers = rows.index_with { |row| upsert(row) }

        link(containers)
        CargoContainer.where.not(id: containers.values.map(&:id)).where(default: true).update_all(default: false, updated_at: Time.current)

        containers.values
      end
    end

    # A key a component or a piece of equipment goes by is left to it: the
    # renders of a key two records carry would go to neither.
    private def rows_from(mapping)
      raise ArgumentError, "no containers listed" unless mapping.is_a?(Hash) && mapping["containers"].is_a?(Array)

      rows = mapping["containers"].select { |row| valid?(row) }.uniq { |row| row["key"] }
      keys = rows.pluck("key")
      taken = [Component, Equipment].flat_map { |klass| klass.where(sc_key: keys).pluck(:sc_key) }.to_set

      rows.reject { |row| taken.include?(row["key"]) }
    end

    private def valid?(row)
      ok = row.is_a?(Hash) && row["key"].is_a?(String) && row["key"].present? && row["size"].is_a?(Numeric) && row["size"].positive?

      @logger.call(:warn, "cargo container is malformed, skipped: #{row.to_json.truncate(120)}") unless ok
      ok
    end

    private def upsert(row)
      container = CargoContainer.find_or_initialize_by(sc_key: row["key"])
      container.update!(
        name: row["name"].presence || row["key"],
        size: row["size"],
        default: row["default"] == true
      )
      container
    end

    private def link(containers)
      keys = containers.keys.flat_map { |row| commodity_keys(row) }.uniq
      ids = Commodity.where(sc_key: keys).pluck(:sc_key, :id).to_h
      unknown = keys - ids.keys
      @logger.call(:info, "no commodity for #{unknown.size} keys: #{unknown.join(", ")}") if unknown.any?

      claimed = {}
      wanted = containers.flat_map { |row, container|
        commodity_keys(row).filter_map { |key|
          next unless ids[key]

          owner = claimed[[key, container.size]] ||= container.sc_key
          if owner != container.sc_key
            @logger.call(:warn, "#{key} has two containers of #{container.size.to_f} SCU, took #{owner} over #{container.sc_key}")
            next
          end

          [container.id, ids[key]]
        }
      }.to_set

      present = CargoContainerCommodity.all.index_by { |link| [link.cargo_container_id, link.commodity_id] }

      CargoContainerCommodity.where(id: present.except(*wanted).values.map(&:id)).delete_all
      now = Time.current
      missing = wanted.reject { |pair| present.key?(pair) }
        .map { |cargo_container_id, commodity_id| {cargo_container_id:, commodity_id:, created_at: now, updated_at: now} }
      CargoContainerCommodity.insert_all!(missing) if missing.any?
    end

    private def commodity_keys(row)
      Array.wrap(row["commodities"]).grep(String).map(&:downcase).uniq
    end
  end
end
