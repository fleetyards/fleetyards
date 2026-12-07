module ScData
  module Loader
    # Ores first, so a rock can point at what it holds. Runs after commodities
    # and locations, which the two link to.
    class MiningLoader < ::ScData::Loader::BaseLoader
      def all
        ores = load_items("ores")
        deposits = load_items("deposits")

        loaded_ores = tracked(ores).filter_map { |ore_data| ore(ore_data)&.id }

        retire_absent(Ore, loaded_ores)
        retire_absent_builds(OreBuild, :ore_id, loaded_ores)

        loaded_deposits = tracked(deposits).filter_map { |deposit_data| deposit(deposit_data)&.id }

        retire_absent(Deposit, loaded_deposits)
        retire_absent_builds(DepositBuild, :deposit_id, loaded_deposits)

        prune_builds(OreBuild)
        prune_builds(DepositBuild)
      end

      def ore(ore_data)
        return if ore_data["sc_ref"].blank? || ore_data["key"].blank?

        ore = Ore.find_by(sc_ref: ore_data["sc_ref"])
        ore ||= Ore.find_by(sc_key: ore_data["key"])
        ore ||= Ore.new

        Ore.transaction do
          params = {
            sc_ref: ore_data["sc_ref"],
            sc_key: ore_data["key"],
            name: ore_data["name"],
            version: sc_version
          }

          # On the shared row, so only the environment readers get by default
          # writes it: a ptu load must not hand live readers a ptu commodity.
          params[:commodity] = commodities[ore_data["commodity_sc_key"]] if default_environment? || ore.new_record?

          apply(ore, params)

          apply_build(ore, ore_data.slice(*OreBuild::FACTS.map(&:to_s)))
        end

        ore
      end

      def deposit(deposit_data)
        return if deposit_data["sc_ref"].blank? || deposit_data["key"].blank?

        deposit = Deposit.find_by(sc_ref: deposit_data["sc_ref"])
        deposit ||= Deposit.find_by(sc_key: deposit_data["key"])
        deposit ||= Deposit.new

        Deposit.transaction do
          apply(deposit, {
            sc_ref: deposit_data["sc_ref"],
            sc_key: deposit_data["key"],
            name: deposit_data["name"],
            version: sc_version
          })

          build = apply_build(deposit, deposit_data.slice(*DepositBuild::FACTS.map(&:to_s)))

          persist_ores(build, deposit_data["parts"])
          persist_spawns(build, deposit_data["spawns"])
        end

        deposit
      end

      # A rock may list one ore more than once, each slice with its own range.
      # The slices are rolled together and the maximums of a rock add up to a
      # hundred, so the ore's share of the rock is their sum.
      private def persist_ores(build, parts)
        now = Time.zone.now

        rows = Array.wrap(parts).group_by { |part| part["ore_key"] }.filter_map.with_index do |(key, slices), position|
          ore_id = ore_ids[key]

          next if ore_id.blank?

          {
            id: SecureRandom.uuid,
            deposit_build_id: build.id,
            ore_id:,
            min_percentage: slices.sum { |slice| slice["min_percentage"].to_f },
            max_percentage: slices.sum { |slice| slice["max_percentage"].to_f },
            position:,
            created_at: now,
            updated_at: now
          }
        end

        replace_rows(build, DepositOre, rows)
      end

      private def persist_spawns(build, spawns)
        now = Time.zone.now

        rows = Array.wrap(spawns).map do |spawn|
          {
            id: SecureRandom.uuid,
            deposit_build_id: build.id,
            location_id: location_ids[spawn["location_sc_key"].to_s.downcase],
            provider_key: spawn["provider_key"],
            name: spawn["name"],
            share: spawn["share"],
            created_at: now,
            updated_at: now
          }
        end

        replace_rows(build, DepositSpawn, rows)
      end

      # Rewritten wholesale, like a faction's ladders: nothing points at these
      # rows, and a build that drops one has to lose it.
      private def replace_rows(build, model, rows)
        model.where(deposit_build_id: build.id).delete_all unless build.previously_new_record?

        return if rows.blank?

        model.insert_all!(rows)

        stats[model.name][:created] += rows.size
      end

      private def ore_ids
        @ore_ids ||= Ore.pluck(:sc_key, :id).to_h
      end

      private def commodities
        @commodities ||= Commodity.where.not(sc_key: nil).index_by(&:sc_key)
      end

      # Bodies are keyed in mixed case on the starmap ("Stanton1a") and in
      # lower case in their spawn presets.
      private def location_ids
        @location_ids ||= Location.pluck(:sc_key, :id).to_h { |key, id| [key.downcase, id] }
      end
    end
  end
end
