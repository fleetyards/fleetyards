module Rsi
  class ModelsLoader < ::Rsi::BaseLoader
    REFRENCE_MODEL_PRICE = 60
    OWN_SIZES = [::Model::VEHICLE_SIZE, "snub"].freeze

    attr_accessor :hardpoints_loader, :manufacturers_loader, :pledge_store_loader

    # Matrix name to validation message, for the ships the full run left out.
    attr_reader :skipped_ships

    def initialize(options = {})
      super

      @skipped_ships = {}
      self.manufacturers_loader = ::Rsi::ManufacturersLoader.new
      self.hardpoints_loader = ::Rsi::HardpointsLoader.new
      self.pledge_store_loader = ::Rsi::PledgeStoreLoader.new
    end

    def all
      models = load_data

      models.each do |data|
        next if blocked(data["id"])

        sync_model(data)
      rescue ActiveRecord::RecordInvalid => e
        # Only a record we refuse is that ship's own problem. Anything else,
        # such as RSI being unreachable, would fail every ship after it too.
        Rails.logger.error("Rsi::ModelsLoader: #{data["name"]} was skipped: #{e.message}")
        skipped_ships[data["name"]] = e.message
      end

      cleanup_variants
    end

    def one(rsi_id)
      models = load_data

      model_data = models.find { |model| model["id"].to_s == rsi_id.to_s }

      return if model_data.blank?

      sync_model(model_data) unless blocked(rsi_id)

      cleanup_variants
    end

    # A model without an rsi_id is reloaded through the entry the full run
    # would adopt it from, so a game-file ship links up on its own reload.
    def one_for(model)
      model_data = load_data.find do |data|
        model.rsi_id.present? ? data["id"].to_s == model.rsi_id.to_s : matrix_entry_for?(model, data)
      end

      return false if model_data.blank? || blocked(model_data["id"])

      sync_model(model_data)

      cleanup_variants

      true
    end

    def store_changes
      pledge_store_loader.changed_fields
    end

    def without_standalone
      pledge_store_loader.without_standalone
    end

    def sync_model(data)
      model_for_paint = find_model_for_paint(data)
      model = if model_for_paint.present?
        create_or_update_paint(data, model_for_paint.id)
      else
        create_or_update_model(data)
      end

      unless paint?(data)
        sleep 5 unless Rails.env.test?
        pledge_store_loader.run(model)
        # Called for every ship, not only for one whose manufacturer is unset:
        # the loader is the only thing that fills a manufacturer's logo and its
        # RSI metadata, and guarding the call on `model.manufacturer.blank?`
        # meant it was reached for a newly created model and never again.
        manufacturer = manufacturers_loader.one(data["manufacturer"])
        model.manufacturer = manufacturer if model.manufacturer.blank?
        hardpoints_loader.all(model, data["compiled"])
      end

      model.hidden = false

      model.save!
    end

    private def matrix_foci?(model)
      model.foci.empty? ||
        model.foci == ::Model.normalize_value_for(:foci, ::Models::FocusMapping.call(model.rsi_focus).foci)
    end

    # Whether the live size is the matrix's to change. One that differs from its
    # last wording was picked by hand. Vehicles and snubs are never its to change:
    # it rates both on the ship scale, so its "Medium" for one is not our medium.
    private def matrix_size?(model)
      return true if model.size.blank?
      return false if OWN_SIZES.include?(model.size)

      model.size == ::Model.normalize_value_for(:size, model.rsi_size)
    end

    private def existing_model_for(data)
      Model.find_by(rsi_id: data["id"]) ||
        Model.find_by(rsi_id: nil, name: strip_name(data["name"])) ||
        unlisted_model_for(data)
    end

    # The name check only narrows the matrix down before the lookup the full run
    # uses decides, which keeps its rules on ambiguity and other manufacturers.
    private def matrix_entry_for?(model, data)
      return false if paint?(data)

      prefixes = model.manufacturer&.name_prefixes || []
      named_alike = strip_name(data["name"].to_s) == model.name ||
        comparable_name(data["name"], prefixes) == comparable_name(model.name, prefixes)

      named_alike && existing_model_for(data) == model
    end

    private def create_or_update_model(data)
      model = existing_model_for(data)
      if model.blank?
        model = Model.create!(
          rsi_id: data["id"],
          name: strip_name(data["name"]),
          manufacturer: manufacturers_loader.one(data["manufacturer"])
        )
      end

      # An unlinked model's timestamp is when it was created, not a matrix
      # revision, so it must not make the matrix data look already applied.
      model.last_updated_at = nil if model.rsi_id.blank?

      updates = {
        rsi_id: data["id"],
        rsi_chassis_id: data["chassis_id"],
        last_updated_at: new_time_modified(data)
      }

      if model_updated(model, data) || model.production_status.blank?
        if ::Model::PRODUCTION_STATUSES.include?(data["production_status"]) && !model.in_game?
          updates[:production_status] = data["production_status"]
        end
        updates[:production_note] = data["production_note"]
      end

      %w[length beam height mass].each do |attr|
        updates["rsi_#{attr}"] = data[attr].to_d
        updates[attr.to_sym] = data[attr].to_d if (model_updated(model, data) && data[attr].to_d != model.send(:"rsi_#{attr}").to_d) || model.send(attr).blank? || model.send(attr).zero?
      end

      updates[:rsi_description] = data["description"]
      updates[:description] = data["description"] if (model_updated(model, data) && data["description"] != model.rsi_description) || model.description.blank?

      # A flying ship the game files know takes its cargo from its holds; the
      # page's figure only stands for one that is not flying yet.
      updates[:rsi_cargo] = nil_or_decimal(data["cargocapacity"])
      cargo_from_holds = updates.fetch(:production_status, model.production_status) == "flight-ready" && model.in_game?
      updates[:cargo] = nil_or_decimal(data["cargocapacity"]) if !model.keep_cargo && !cargo_from_holds && ((model_updated(model, data) && nil_or_decimal(data["cargocapacity"]) != model.rsi_cargo) || model.cargo.blank? || model.cargo.zero?)

      # The matrix now gives one figure, min and max alike. Where it still gives a
      # range the upper end is the one the game files agree with. The game files
      # own the crew column, so the matrix only fills a gap on a ship that is not
      # flying yet.
      crew = [data["max_crew"], data["min_crew"]].map { |value| nil_or_decimal(value) }.find { |value| value&.positive? }
      updates[:rsi_crew] = crew
      flight_ready = updates.fetch(:production_status, model.production_status) == "flight-ready"
      updates[:crew] = crew if !flight_ready && model.read_attribute(:crew).blank?

      scm_speed = nil_or_decimal(data["scm_speed"])
      updates[:rsi_scm_speed] = scm_speed
      updates[:scm_speed] = scm_speed if (model_updated(model, data) && scm_speed != model.rsi_scm_speed) || model.scm_speed.blank? || model.scm_speed.zero?

      # These four asked whether the *matrix* value was missing, where every other
      # field asks whether the live one is. The matrix supplies none of them for
      # 244 of 246 ships, so the answer was always yes and the live value was
      # overwritten on every run -- with `nil`, since the matrix has nothing to
      # put there. The game-file loader owns these fields and refilled them
      # afterwards, so the values flapped between correct and empty depending on
      # which loader ran last, and an admin correction could never survive.
      #
      # A source may not overwrite a value with nothing, which is what the
      # `value.present?` guard says. The shadow column is still written either
      # way, so the change detector keeps working.
      {max_speed: "afterburner_speed", pitch: "pitch_max", yaw: "yaw_max", roll: "roll_max"}.each do |attr, key|
        value = nil_or_decimal(data[key])
        updates["rsi_#{attr}"] = value

        next if value.blank?

        updates[attr] = value if (model_updated(model, data) && value != model.send(:"rsi_#{attr}")) || model.send(attr).blank? || model.send(attr).zero?
      end

      type = ::Model.normalize_value_for(:classification, data["type"])
      updates[:ground] = true if type == "ground" && model_updated(model, data) && type != model.classification

      # The keys follow any rewording, whether or not RSI moved
      # `time_modified`: RSI rewords ships without it, and once the shadow has
      # taken the new wording nothing would ever differ again. Only keys the
      # matrix put there follow: ones that differ from what its last wording
      # maps to were picked by hand, and a reworded matrix must not undo that.
      # Stealth is only ever turned on: the matrix never says a ship is not
      # stealthy, and an admin may have said it is.
      updates["rsi_focus"] = data["focus"]
      if (data["focus"].present? && data["focus"] != model.rsi_focus) || model.rsi_focus.blank?
        mapped = ::Models::FocusMapping.call(data["focus"])
        updates[:foci] = mapped.foci if mapped.foci.any? && matrix_foci?(model)
        updates[:stealth] = true if mapped.stealth

        if mapped.unknown.any?
          Rails.logger.warn("Rsi::ModelsLoader: #{data["name"]} has a focus we cannot place: #{mapped.unknown.join(", ")}")
        end
      end

      # The matrix mixes its own spellings -- 109 ships "Small" against 3
      # "small" in one snapshot -- and `Model` downcases what it is given, so
      # all that is left to decide here is whether the word is one we know. An
      # unrecognised size fails the model's validation, and a failed validation
      # on this update takes every other field with it, so it is logged and
      # skipped rather than written.
      #
      # A row with no size writes nothing, per the rule above: the matrix
      # carries none for the ten largest ground vehicles, which are exactly the
      # ones 20260920110000 fills in. Copying that absence over would undo the
      # backfill on the next run -- or fail the whole update, since a vehicle
      # placed on the ladder may not stop being a vehicle.
      #
      # Like the focus, the size follows whether or not RSI moved
      # `time_modified`: it resizes ships without it.
      updates["rsi_size"] = data["size"]
      if data["size"] != model.rsi_size && matrix_size?(model)
        size = data["size"].to_s.strip.downcase.presence

        if ::Model::SIZES.include?(size)
          updates["size"] = size
        elsif size.present?
          Rails.logger.warn("Rsi::ModelsLoader: #{data["name"]} has an unknown size #{data["size"].inspect}, not recorded")
        end
      end

      # As with the size: a type we cannot place would fail the validation and
      # take the whole update with it.
      updates[:rsi_classification] = data["type"]
      if (model_updated(model, data) && data["type"] != model.rsi_classification) || model.classification.blank?
        if ::Model::CLASSIFICATIONS.include?(type)
          updates[:classification] = type
        elsif type.present?
          Rails.logger.warn("Rsi::ModelsLoader: #{data["name"]} has an unknown type #{data["type"].inspect}, not recorded")
        end
      end

      updates[:rsi_store_url] = data["url"]
      updates[:store_url] = data["url"] if (model_updated(model, data) && data["url"] != model.rsi_store_url) || model.store_url.blank?

      updates[:rsi_name] = data["name"].strip
      updates[:name] = strip_name(data["name"]) if (model_updated(model, data) && data["name"] != model.rsi_name) || model.name.blank?

      unless model.update(updates.merge(update_reason: :rsi_loader))
        Rails.logger.warn("Rsi::ModelsLoader: #{data["name"]} was not updated: #{model.errors.full_messages.to_sentence}")
      end

      load_store_image(model, data["media"][0])

      model
      # rescue ActiveRecord::RecordInvalid => e
      #   puts "Error: #{e.message}"
      #   puts "Data: #{data.inspect}"
      #   raise e
    end

    # Game-file models carry the export's spelling ("MOLE" for "Mole", a dropped
    # hyphen, a manufacturer prefix), which an exact name lookup misses. Only an
    # unambiguous match is adopted: merging the wrong ship is worse than a
    # duplicate an admin can see.
    private def unlisted_model_for(data)
      return if data["manufacturer"].blank?

      manufacturer = manufacturers_loader.one(data["manufacturer"])
      prefixes = manufacturer.name_prefixes
      target = comparable_name(data["name"], prefixes)
      return if target.blank?

      candidates = Model.where(rsi_id: nil, manufacturer:).select do |candidate|
        comparable_name(candidate.name, prefixes) == target
      end

      candidates.first if candidates.one?
    end

    private def comparable_name(name, prefixes)
      stripped = prefixes.lazy
        .map { |prefix| name.to_s.sub(/\A#{Regexp.escape(prefix)}\s+/i, "") }
        .find { |candidate| candidate != name.to_s } || name.to_s

      stripped.downcase.gsub(/[^a-z0-9]/, "")
    end

    private def create_or_update_paint(data, model_id)
      paint = ModelPaint.find_or_create_by!(rsi_id: data["id"])

      updates = {
        last_updated_at: new_time_modified(data),
        model_id:
      }

      updates[:rsi_description] = data["description"]
      updates[:description] = data["description"] if (model_updated(paint, data) && data["description"] != paint.rsi_description) || paint.description.blank?

      updates[:rsi_store_url] = data["url"]
      updates[:store_url] = data["url"] if (model_updated(paint, data) && data["url"] != paint.rsi_store_url) || paint.store_url.blank?

      if model_updated(paint, data) || paint.production_status.blank?
        updates[:production_status] = data["production_status"]
        updates[:production_note] = data["production_note"]
      end

      updates[:rsi_name] = data["name"].strip
      updates[:name] = PaintsImporter.paint_mapping(strip_name(data["name"])) if (model_updated(paint, data) && data["name"] != paint.rsi_name) || paint.name.blank?

      paint.update(updates)

      load_store_image(paint, data["media"][0])

      paint
    end

    private def load_store_image(model, media_data)
      return unless fetch_images?

      updated_at = store_images_updated_at(media_data)
      up_to_date = updated_at.present? && model.store_images_updated_at.present? && model.store_images_updated_at >= updated_at

      store_image_url = media_url(media_data["images"]["store_hub_large"])

      return if store_image_url.blank?

      image_url = store_image_url.gsub("store_hub_large", "source")

      attach_image_from_url(model, :rsi_store_image, image_url) unless up_to_date
      attach_image_from_url(model, :store_image, image_url) unless model.store_image.attached?

      model.store_images_updated_at = media_data["time_modified"] if model.rsi_store_image.attached?
      model.save
    end

    private def find_model_for_paint(data)
      mapping = paint_mapping.find { |item| item[:rsi_id] == data["id"].to_i }

      return if mapping.blank?

      model_rsi_id = mapping[:model_rsi_id]

      return if model_rsi_id.blank?

      Model.find_by(rsi_id: model_rsi_id)
    end

    private def store_images_updated_at(media_data)
      Time.zone.parse(media_data["time_modified"])
    rescue
      nil
    end

    private def new_time_modified(data)
      Time.zone.parse(data["time_modified.unfiltered"])
    rescue ArgumentError
      nil
    end

    private def model_updated(model, data)
      model.last_updated_at.blank? || model.last_updated_at < new_time_modified(data)
    end

    private def paint?(data)
      paint_mapping.any? { |item| item[:rsi_id] == data["id"].to_i }
    end

    private def paint_mapping
      [
        {
          # Carrack
          rsi_id: 206,
          model_rsi_id: 62
        }, {
          # Ballista
          rsi_id: 185,
          model_rsi_id: 183
        }, {
          rsi_id: 184,
          model_rsi_id: 183
        }, {
          # Caterpillar
          rsi_id: 194,
          model_rsi_id: 24
        }, {
          rsi_id: 125,
          model_rsi_id: 24
        }, {
          # Phoenix
          rsi_id: 156,
          model_rsi_id: 49
        }, {
          # Cutlass
          rsi_id: 193,
          model_rsi_id: 56
        }, {
          # Hammerhead
          rsi_id: 195,
          model_rsi_id: 151
        }, {
          # Reclaimer
          rsi_id: 196,
          model_rsi_id: 51
        }, {
          # Mole
          rsi_id: 202,
          model_rsi_id: 201
        }, {
          rsi_id: 203,
          model_rsi_id: 201
        }, {
          # Mustang
          rsi_id: 172,
          model_rsi_id: 65
        }, {
          # Nautilus
          rsi_id: 187,
          model_rsi_id: 186
        }, {
          # Archimedes
          rsi_id: 207,
          model_rsi_id: 104
        }, {
          # Valkyrie
          rsi_id: 171,
          model_rsi_id: 169
        }
      ]
    end

    private def blocklist
      [{
        rsi_id: 205,
        replacements: [{
          rsi_id: 62,
          paint_rsi_id: 205
        }, {
          rsi_id: 192
        }]
      }, {
        rsi_id: 204,
        replacements: [{
          rsi_id: 62
        }, {
          rsi_id: 192
        }]
      }]
    end

    private def blocked(rsi_id)
      blocklist.find { |item| item[:rsi_id] == rsi_id.to_i }
    end

    private def cleanup_variants
      cleanup_paints
      cleanup_blocked
    end

    private def cleanup_paints
      ModelPaint.where.not(rsi_id: nil).find_each do |paint|
        model = Model.find_by(rsi_id: paint.rsi_id)
        next if model.blank?

        # Repointing a vehicle at the paint it should always have been is a
        # correction to our own catalogue, not a repaint the owner chose.
        PaperTrail.request(enabled: false) do
          # A gallery image of the folded model goes with the model, so only an
          # upload keeps the ship from showing the paint it was bought as.
          Vehicle.where(model_id: model.id).find_each do |vehicle|
            picture = paint if paint.store_image.attached? && !vehicle.image.attached?
            next unless vehicle.update(model_id: paint.model_id, picture:)

            vehicle.vehicle_paints.find_or_create_by!(model_paint: paint)
          end
        end

        model.destroy
      end
    end

    private def cleanup_blocked
      blocklist.each do |item|
        model = Model.find_by(rsi_id: item[:rsi_id])
        next if model.blank?

        replacements = item[:replacements].map { |replacement| replacement.merge(model: Model.find_by!(rsi_id: replacement[:rsi_id])) }

        # A blocked model is replaced under the owner without them asking.
        PaperTrail.request(enabled: false) do
          Vehicle.where(model_id: model.id, loaner: false).find_each do |vehicle|
            next if replacements.first[:model].blank?

            vehicle.update(model_id: replacements.first[:model].id)
            replacements.each_with_index do |replacement, index|
              next if index.zero?

              replacement_model = replacement[:model]
              next if replacement_model.blank?

              paint = ModelPaint.find_by!(rsi_id: replacement[:paint_rsi_id]) if replacement[:paint_rsi_id].present?

              Vehicle.create(
                model_id: replacement_model.id, user_id: vehicle.user_id,
                model_paint_ids: [paint&.id].compact,
                picture: (paint if paint&.store_image&.attached?)
              )
            end
          end
        end

        model.destroy
      end
    end
  end
end
