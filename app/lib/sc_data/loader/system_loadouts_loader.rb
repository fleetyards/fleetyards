# frozen_string_literal: true

module ScData
  module Loader
    # The fittings the game itself ships on a hull the catalogue already has:
    # what Wikelo's Emporium, PYAM and Recco Battaglia hand out, what Teach's
    # Ship Shop in Levski sells, and the referral Gladius. The export describes
    # each as a ship of its own; what sets it apart from the ship it extends is
    # the parts and the paint it comes with, so it is kept as a loadout of that ship which
    # nobody owns.
    #
    # An admin can say the same of any other unlisted ship, and that choice wins
    # over what is recognised here.
    #
    # Runs after the modules load: a module slot is fitted with a `ModelModule`,
    # and those are linked to their slots there.
    class SystemLoadoutsLoader < ::ScData::Loader::BaseLoader
      # Ships named after no vendor that are still handed out or sold as a
      # fitting.
      NAMES = {
        "aegs_gladius_dunlevy" => "Dunlevy",
        "anvl_carrack_expedition" => "Expedition",
        "anvl_hornet_f7cm_mk2_heartseeker" => "Heartseeker",
        "cnou_mustang_alpha_citizencon2018" => "CitizenCon 2948",
        "drak_caterpillar_pirate" => "Pirate",
        "krig_p72_archimedes_emerald" => "Emerald"
      }.freeze

      # The paint of a ship sold in a livery of its own, whose export leaves the
      # paint slot empty.
      PAINTS = {
        "anvl_carrack_expedition" => "Carrack Expedition",
        "cnou_mustang_alpha_citizencon2018" => "Mustang Alpha Vindicator",
        "drak_caterpillar_pirate" => "Pirate Edition",
        "krig_p72_archimedes_emerald" => "P-72 Archimedes Emerald"
      }.freeze

      PAINT_SLOT = /\Ahardpoint_paint/i

      # Whose identifier does not extend the ship it is built on.
      BASE_SHIPS = {
        "anvl_hornet_f7_mk2_collector_mod" => "anvl_hornet_f7cm_mk2"
      }.freeze

      # Both PYAM fittings of a ship carry one name, so the identifier says
      # which is which.
      PYAM_KINDS = {
        "stealthindustrial" => "Stealth Industrial",
        "stealth" => "Stealth",
        "military" => "Military"
      }.freeze

      # Battaglia's rewards. "Alliance" alone is too common a word to match on.
      ALLIANCE = /_btala\z/

      # One row serves every environment, so the one readers get by default
      # writes it.
      def applies?
        default_environment?
      end

      def all
        return unless applies?

        loaded = []

        ::ScData::Source.with(source) do
          fittings = tracked(system_fittings)
          fittings.each do |identifier, name, model|
            loadout = load_loadout(identifier, name, model)
            loaded << loadout.id if loadout
          end
        end

        retire_absent_loadouts(loaded)
      end

      private def system_fittings
        known = ::Model.all.index_by(&:sc_data_identifier).except(nil)

        Dir.glob(export_path.join("models", "*.json")).sort.filter_map do |file|
          identifier = File.basename(file, ".json")
          next if known.key?(identifier)
          next [identifier, *chosen[identifier]] if chosen.key?(identifier)
          next if ::ScData::UnlistedModels::MARKERS.any? { |marker| identifier.include?(marker) }

          name = loadout_name(identifier, JSON.parse(File.read(file))["name"].to_s)
          model = base_model(identifier, known) if name
          [identifier, name, model] if model
        end
      end

      # The name and the ship an admin gave an unlisted ship.
      private def chosen
        @chosen ||= ::ScDataUnlistedModel.loadouts.includes(:model).select(&:model)
          .to_h { |entry| [entry.identifier, [entry.loadout_name, entry.model]] }
      end

      private def loadout_name(identifier, ship_name)
        return NAMES[identifier] if NAMES.key?(identifier)
        return "Alliance" if identifier.match?(ALLIANCE)
        return "Teach's Special" if ship_name.match?(/\bteach's special\b/i)

        if (special = ship_name[/\bwikelo\b.*/i])
          return special.casecmp?("wikelo") ? "Wikelo Special" : special.strip
        end
        return unless ship_name.match?(/\bpyam\b/i)

        ["PYAM Exec", PYAM_KINDS[identifier.rpartition("_").last]].compact.join(" ")
      end

      # The longest ship identifier this one extends.
      private def base_model(identifier, known)
        return known[BASE_SHIPS[identifier]] if BASE_SHIPS.key?(identifier)

        stem = known.keys.select { |key| identifier.start_with?("#{key}_") }.max_by(&:length)
        known[stem]
      end

      private def load_loadout(identifier, name, model)
        data = load_item("models/#{identifier}")
        items = fitting_items(model, data)
        paint = paint_for(identifier, model, data)
        # With neither parts nor a paint of its own, it is the ship as it comes.
        return if paint.nil? && items == stock_module_items(model)

        loadout = loadout_for(identifier, model)
        loadout.assign_attributes(name:, kind: "fleetyards", public: true, sc_ref: data["ref"], model_paint: paint)
        loadout.item_list = items if items.to_set != saved_items(loadout).to_set

        # Saving touches every ship flying it, so a build that changes nothing
        # about the fitting only moves the version.
        if loadout.changed? || loadout.item_list
          apply(loadout, sc_version:)
        else
          loadout.update_columns(sc_version:) if loadout.sc_version != sc_version
          count(loadout, :unchanged)
        end

        loadout
      end

      private def paint_for(identifier, model, data)
        return model.paints.find_by(name: PAINTS[identifier]) if PAINTS.key?(identifier)

        slot = Array(data["loadout"]).find { |entry| entry["name"].to_s.match?(PAINT_SLOT) }
        component = resolve_component(slot) if slot
        return if component.nil?

        # One livery is a paint on every variant of the hull and is linked to
        # one of them, so on the others only its name tells.
        livery = ::PaintComponentMatcher.normalize(component.name.to_s.sub(::PaintComponentMatcher::LIVERY_SUFFIX, ""))
        paints = model.paints.to_a
        paints.find { |paint| paint.component_id == component.id } ||
          paints.select { |paint| livery.end_with?(::PaintComponentMatcher.normalize(paint.name)) }
            .max_by { |paint| paint.name.length }
      end

      # A catalogue that gained the ship this one is really built on moves it
      # there; on the ship it was on before, it fits nothing.
      private def loadout_for(identifier, model)
        loadout = ::VehicleLoadout.find_by(sc_key: identifier)
        return loadout if loadout&.model_id == model.id

        loadout&.destroy!
        ::VehicleLoadout.new(sc_key: identifier, model:)
      end

      private def saved_items(loadout)
        loadout.items.map { |item| item_attributes(item.slot_path, item.item_type, item.item_id) }
      end

      # What the fitting holds that the ship does not come with, from the hull
      # down: what a slot comes with depends on the part above it, so each level
      # is read off the slots the levels above leave.
      #
      # Slots a loadout does not show -- doors, winglets, fuel pods -- are left
      # out, as nothing would read them.
      private def fitting_items(model, data)
        items = stock_module_items(model)
        level = resolve_loadout(data, model:).map { |slot| [slot.name, slot] }
        named = named_paths(data["loadout"])

        while level.any?
          slots = ::LoadoutSlots.new(model, items)
          items = level.reduce(items) do |list, (path, fitted)|
            slot = slots[path] if slots.fittable?(path)
            slot ? fit(list, model, slot, fitted, named) : list
          end
          level = level.flat_map do |(path, fitted)|
            fitted.children.map { |child| ["#{path}/#{child.name}", child] }
          end
        end

        items.sort_by { |item| item[:slot_path] }
      end

      private def fit(items, model, slot, fitted, named)
        return items if fitted.retain_only

        path = slot.path
        component = fitted.component
        # A part the export names and the catalogue does not have: the slot
        # keeps what the ship comes with rather than reading as emptied.
        return items if component.nil? && named.include?(path)
        return fit_module(items, model, path, component) if slot.module_slot?
        return items if component&.id == slot.stock&.id

        items + [item_attributes(path, component ? "Component" : ::VehicleLoadoutItem::EMPTY, component&.id)]
      end

      private def fit_module(items, model, path, component)
        rest = items.reject { |item| item[:slot_path] == path }
        return rest if component.nil?

        fitted = module_at(model, path, component)
        fitted ? rest + [item_attributes(path, "ModelModule", fitted)] : items
      end

      private def module_at(model, path, component)
        ::ModuleHardpoint.where(model:, slot: path).joins(:model_module)
          .where("lower(model_modules.sc_key) = ?", component.sc_key.to_s.downcase)
          .pick(:model_module_id)
      end

      # A loadout that leaves a module slot out leaves it empty, so the modules
      # a ship comes with are named.
      private def stock_module_items(model)
        ::ModuleHardpoint.stock_modules(model)
          .map { |slot, module_id| item_attributes(slot, "ModelModule", module_id) }
          .sort_by { |item| item[:slot_path] }
      end

      private def item_attributes(slot_path, item_type, item_id)
        {slot_path:, item_type:, item_id:}
      end

      private def named_paths(entries, parent = nil)
        Array(entries).each_with_object(Set.new) do |entry, paths|
          path = [parent, entry["name"].to_s.downcase].compact.join("/")
          paths << path if entry["key"].present? || entry["ref"].present?
          paths.merge(named_paths(entry["loadout"], path))
        end
      end

      # Kept, as ships may fly it, and no longer offered. Whatever build it was
      # last in: nothing else says a new build dropped it.
      private def retire_absent_loadouts(loaded)
        return if loaded.blank?

        ::VehicleLoadout.system.where.not(id: loaded).where.not(sc_version: nil).update_all(sc_version: nil)
      end
    end
  end
end
