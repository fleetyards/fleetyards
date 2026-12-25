# frozen_string_literal: true

module GameSync
  # The model a game class name belongs to. The game names every variant and
  # livery on its own (`ANVL_Ballista_EA_Outlaw`); the hangar knows the ship.
  class ModelMatcher
    def match(class_name)
      identifier = class_name.to_s.strip.downcase
      return if identifier.blank?

      models_by_identifier[identifier] || decided(identifier) || base_model_for(identifier)
    end

    # An admin already said what an unlisted game key is: a model of its own,
    # a livery of the ship it extends, or a loadout of a ship.
    private def decided(identifier)
      entry = decisions[identifier]
      return if entry.nil?

      case entry.decision
      when "model", "loadout" then entry.model
      when "paint" then entry.base_model
      end
    end

    # The longest known identifier this one extends.
    private def base_model_for(identifier)
      stem = models_by_identifier.keys
        .select { |known| identifier.start_with?("#{known}_") }
        .max_by(&:length)

      models_by_identifier[stem] if stem
    end

    private def models_by_identifier
      @models_by_identifier ||= Model.all.index_by(&:sc_data_identifier).except(nil)
    end

    private def decisions
      @decisions ||= ScDataUnlistedModel.where(decision: %w[model paint loadout])
        .includes(:model, :base_model)
        .index_by { |entry| entry.identifier.downcase }
    end
  end
end
