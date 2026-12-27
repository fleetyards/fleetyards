module ScData
  module Loader
    class BaseLoader
      DEFAULT_BASE_FOLDER = Rails.root.join("data/sc_data").freeze

      # Developer stand-ins CIG leaves in the export: `mine_test` or
      # `behr_lasercannon_s7_idris_m_dummy` borrow a real item's name, so
      # loaded they read as a duplicate of it. Matched on whole key parts. A
      # slot defaulting to one is left empty, or a row kept for a player's
      # inventory would be fitted again on every load.
      TEST_ITEM_PARTS = %w[test dummy].freeze

      # Fills a port the game needs taken and does nothing: the ROC-DS's second
      # radar, next to its real one.
      PLACEHOLDER_ITEMS = %w[radr_s00_fake].freeze

      attr_accessor :sc_version, :sc_environment, :base_folder

      attr_writer :progress

      # The classes are listed inside the method rather than in a constant: every
      # one of them subclasses BaseLoader, so resolving them while this class
      # body is still being evaluated would be a circular load.
      #
      # Order matters -- items resolve their manufacturer, models resolve the
      # components a loadout names, modules hang off models, a system
      # loadout fits both to a ship, and a blueprint
      # resolves against all three of the catalogues a recipe can make or
      # consume. Missions link to the places they take place at, so locations
      # load before them.
      def self.loaders
        [
          ::ScData::Loader::ManufacturersLoader,
          ::ScData::Loader::ItemsLoader,
          ::ScData::Loader::ModelsLoader,
          ::ScData::Loader::ModelModulesLoader,
          ::ScData::Loader::SystemLoadoutsLoader,
          ::ScData::Loader::CommoditiesLoader,
          ::ScData::Loader::EquipmentLoader,
          ::ScData::Loader::BlueprintsLoader,
          ::ScData::Loader::LocationsLoader,
          ::ScData::Loader::GameMissionsLoader,
          ::ScData::Loader::FactionsLoader,
          ::ScData::Loader::MiningLoader
        ]
      end

      # Returns what each loader did, so the job that ran it can keep the counts
      # on its import rather than leaving them only in the log.
      def self.all(progress: nil)
        loaders.filter_map { |loader_class|
          progress&.step(loader_class.name.demodulize.delete_suffix("Loader").underscore)

          loader = loader_class.new
          next unless loader.applies?

          loader.progress = progress

          loader.all

          Rails.logger.info("[sc_data] #{loader_class.name.demodulize}: #{loader.stats_summary}")

          [loader_class.name.demodulize, loader.stats]
        }.to_h
      end

      def initialize(base_folder: DEFAULT_BASE_FOLDER)
        source = ::ScData::Source.current

        self.base_folder = base_folder
        self.sc_version = source.version
        self.sc_environment = source.environment
      end

      # Whether this environment's load has anything for the loader to do. One
      # that does not apply is left out of the report, where writing nothing
      # reads as a catalogue that came back empty.
      def applies?
        true
      end

      # Read on every call rather than built in the constructor: callers set
      # `sc_environment` on a loader they already have -- a load of the
      # preview tree is the same loader pointed somewhere else.
      def export_path
        Pathname(base_folder).join("parsed", sc_environment.to_s)
      end

      # What this run actually did, per model class. `update!` on its own cannot
      # tell a row it rewrote from a row it left alone, so a load that changed
      # nothing and a load that rewrote the catalogue look identical in the logs
      # -- which is exactly what you want to know when a build lands badly.
      #
      # Whether a new build landed is read off the `*Build` classes, which count
      # it as created. The rows of a catalogue that no longer stores the version
      # on them -- Commodity, Equipment -- read unchanged unless a fact changed.
      def stats
        @stats ||= Hash.new { |all, name| all[name] = {created: 0, updated: 0, unchanged: 0} }
      end

      def stats_summary
        return "nothing written" if stats.empty?

        stats.sort.map { |name, counts|
          "#{name} #{counts.map { |bucket, count| "#{bucket}=#{count}" }.join(" ")}"
        }.join(", ")
      end

      # The one write path a load takes. Assigning before saving is what makes
      # the three outcomes distinguishable; `update!` would collapse them.
      def apply(record, params)
        created = record.new_record?

        record.assign_attributes(params)
        changed = record.changed?

        record.save!

        count(record, outcome(created:, changed:))

        record
      end

      # The same values, written to what this build says about the record as well
      # as onto the record itself. Dual-writing is what lets reads move to the
      # build one catalogue at a time instead of in one cut.
      #
      # Keyed on the build, so re-loading one updates it in place while a new
      # build lands beside its predecessor. What that leaves behind is bounded by
      # `prune_builds`.
      def apply_build(record, params)
        build = record.builds.find_or_initialize_by(
          environment: sc_environment,
          version: sc_version
        )

        apply(build, params)

        # A fact reader consults the build, so the association may have cached
        # a nil from before this row existed -- through validations of a save
        # that ran first, or anything that read the record earlier in the load.
        # Dropped rather than left to answer, so whatever reads the record next
        # -- its own save and broadcast included -- sees the build there now is.
        %i[build last_build newest_build_anywhere].each do |association|
          record.association(association).reset if record.class.reflect_on_association(association)
        end

        build
      end

      # The build this loader is writing, which is not always the configured one:
      # a caller can point a loader at another environment's tree.
      def source
        ::ScData::Source.new(version: sc_version, environment: sc_environment)
      end

      # Whether this load writes the environment readers get by default. Links
      # that sit on shared rows -- a terminal's place, a shop's, a mission's --
      # are that environment's to write: a ptu load rewriting them would hand
      # live readers ptu places.
      def default_environment?
        sc_environment.to_s == ::ScData::Source.default.environment.to_s
      end

      # The build equivalent of `retire_absent`. A record the export dropped
      # keeps its row, but it must stop having a row for the build it is no
      # longer part of -- otherwise asking "is this in the current build?" by
      # row existence answers yes for something the build does not carry.
      #
      # Nothing retires on a run that loaded nothing, for the same reason
      # `retire_absent` does not: `where.not(id: [])` is `1=1`.
      def retire_absent_builds(build_class, foreign_key, loaded)
        return 0 if loaded.blank?

        build_class.current(source).where.not(foreign_key => loaded).delete_all
      end

      # Keeps the last few builds of this environment and drops the rest. Run
      # after a load rather than during it, so a build being written is never a
      # candidate for pruning.
      #
      # A record's newest build is never pruned, however old: once the export
      # drops an item, that build is all that still names it for the
      # references that outlive it.
      #
      # Deleted rather than destroyed: these rows describe a build, nothing hangs
      # off them, and a load writes thousands at a time.
      def prune_builds(build_class)
        retained = build_class.retained_versions(sc_environment)

        # `where.not(version: [])` is `1=1`. An environment with nothing retained
        # has nothing loaded either, and must not have its history swept.
        return 0 if retained.blank?

        build_class.where(environment: sc_environment)
          .where.not(version: retained)
          .where.not(id: build_class.newest(source).select(:id))
          .delete_all
      end

      # Validations and callbacks are skipped on purpose where this is used: it
      # sweeps every Model on every load, and the in-game flag is not something
      # a validation or a stored version has an opinion about.
      def apply_columns(record, params)
        record.update_columns(params)

        count(record, :updated)

        record
      end

      private def outcome(created:, changed:)
        return :created if created
        return :updated if changed

        :unchanged
      end

      private def count(record, bucket)
        stats[record.class.name][bucket] += 1
      end

      def load_item(path)
        file_path = export_path.join("#{path}.json")

        return unless file_path.exist?

        JSON.parse(file_path.read)
      end

      def find_item_by_ref(path, ref)
        load_items(path).find { |item| item[:ref] == ref }
      end

      def find_item_by_key(path, key)
        load_items(path).find { |item| item[:key] == key }
      end

      def load_items(path)
        Dir.glob(export_path.join(path, "**", "*.json")).map do |file|
          JSON.parse(File.read(file)).with_indifferent_access
        end
      end

      # The records, counted into the progress as the caller gets through them.
      # Without a total they go on counting towards the one already set.
      private def tracked(records, total: records.size)
        return records if @progress.nil?

        @progress.total = total if total

        Enumerator.new do |yielder|
          records.each do |record|
            yielder << record
            @progress.advance
          end
        end
      end

      # Blank is answered here rather than left to the query: `sc_ref: nil` matches
      # every curated row, so a record naming no maker would be filed under
      # whichever of them the database returned first.
      def lookup_manufacturer(ref)
        return if ref.blank?

        Manufacturer.find_by(sc_ref: ref)
      end

      # The parser carried the artwork into the parsed tree, so attaching it is
      # a local read -- no bucket, no credentials, and it works offline.
      #
      # Guarded on the checksum ActiveStorage itself stores, because attaching
      # an identical file writes a fresh blob every time: a load that changed
      # nothing would otherwise leave a few hundred orphans behind on each run.
      # Nothing is detached when the export stops naming artwork: these
      # attachments are also where an admin's own upload lives -- the eight
      # manufacturers the game names no logo for are exactly the ones somebody
      # filled in by hand -- and a load cannot tell one from the other. A path
      # that changes still replaces what it put there, since the checksum moves
      # with it.
      def attach_icon(record, attachment_name, icon_path)
        attach_parsed_file(record, attachment_name, parsed_icon(icon_path))
      end

      # Any file the parser carried into the parsed tree, under the same guard.
      def attach_parsed_file(record, attachment_name, file)
        return if file.blank? || !File.file?(file)

        attachment = record.public_send(attachment_name)
        checksum = Digest::MD5.file(file).base64digest

        return if attachment.attached? && attachment.blob.checksum == checksum

        File.open(file) do |io|
          attachment.attach(
            io:,
            filename: File.basename(file),
            content_type: Marcel::MimeType.for(name: File.basename(file))
          )
        end
      end

      # The record names the source art -- .tif -- while what was written is the
      # picture the export ships for it, a .png or an .svg, under a path that
      # otherwise matches.
      def parsed_icon(icon_path)
        return if icon_path.blank?

        Dir.glob(
          export_path.join("icons", "#{icon_path.sub(/\.\w+\z/, "")}.*")
        ).first
      end

      # A record the export dropped keeps its row -- a ledger entry or a loadout
      # made against it still has to resolve -- but it must stop claiming a
      # build it is no longer part of, or `current_version` would go on
      # offering it.
      #
      # Re-importing the same build is what makes this necessary: a new build
      # leaves the row on its old version, but a reload of the one we are
      # already on leaves it looking current.
      #
      # A run that loaded nothing retires nothing. `where.not(id: [])` is
      # `1=1`, so an export that failed to sync -- or an environment whose tree
      # does not carry this catalogue at all -- would otherwise take the whole
      # of it in one statement.
      def retire_absent(model, loaded)
        return if loaded.blank?

        model.where(version: sc_version).where.not(id: loaded).update_all(version: nil)
      end

      def update_cargo_holds(hardpoints, update_params)
        cargo_holds = extract_cargo_holds(hardpoints)

        return update_params if cargo_holds.blank?

        update_params[:cargo_holds] = cargo_holds

        update_params
      end

      def extract_type_data(hardpoints, component_type)
        hardpoints.filter_map do |hardpoint|
          if hardpoint.hardpoints.present?
            extract_type_data(hardpoint.hardpoints, component_type)
          else
            next if hardpoint.component.blank?
            next if hardpoint.component.component_type != component_type

            hardpoint.component.type_data
          end
        end.flatten
      end

      def extract_named_type_data(hardpoints, component_type, &select)
        hardpoints.sort_by { |h| h.sc_name.to_s }.filter_map do |hardpoint|
          if hardpoint.hardpoints.present?
            extract_named_type_data(hardpoint.hardpoints, component_type, &select)
          else
            next if hardpoint.component.blank?
            next if hardpoint.component.component_type != component_type
            next if select && !select.call(hardpoint)

            (hardpoint.component.type_data || {}).merge(
              "name" => hardpoint.sc_name,
              "component_name" => hardpoint.component.name
            )
          end
        end.flatten
      end

      # A fitted module's grids are the module's cargo, which a ship's figures
      # add per slot, so the hull counting them too would count them twice.
      def extract_cargo_holds(hardpoints)
        hardpoints.sort_by { |h| h.sc_name.to_s }.filter_map do |hardpoint|
          if hardpoint.component&.component_type == "Module"
            next []
          elsif hardpoint.hardpoints.present?
            extract_cargo_holds(hardpoint.hardpoints)
          else
            next if hardpoint.component.blank?
            next part_cargo_holds(hardpoint) if hardpoint.component.component_type != "CargoGrid"

            hardpoint.component.type_data&.merge("name" => hardpoint.sc_name)
          end
        end.flatten
      end

      # Grids a fitted part carries on its own ports, which the ship's loadout
      # never names: a salvage filler station's crate grid. A hidden part is
      # skipped, its grids are already promoted onto the ship.
      #
      private def part_cargo_holds(hardpoint)
        return [] if hardpoint.component.hidden?

        crate_size = hardpoint.component.type_data&.dig("salvage", "crates", "max_size")

        hardpoint.component.hardpoints.sort_by { |h| h.sc_name.to_s }.filter_map do |sub_hardpoint|
          next if sub_hardpoint.component&.component_type != "CargoGrid"

          hold = sub_hardpoint.component.type_data&.merge("name" => "#{hardpoint.sc_name}-#{sub_hardpoint.sc_name}")
          crate_size ? cap_container_size(hold, crate_size) : hold
        end
      end

      # A filler station's grid holds the crates the station packs, 1 SCU on
      # most salvage ships where the grid's floor alone would take a 4 SCU box.
      # The game's own `maxPermittedItemSize` reads 1 SCU on nearly every grid,
      # cargo bays included, and is no help here.
      private def cap_container_size(hold, size)
        return hold if hold.blank? || hold.dig("max_container_size", "size").to_i <= size

        container = ::ScData::CargoFinder::CARGO_CONTAINER_DIMENSIONS.find { |entry| entry[:size] == size }
        return hold if container.blank?

        hold.merge("max_container_size" => {"size" => size, "dimensions" => container[:dimensions].stringify_keys})
      end

      # One hardpoint the loadout says should exist: resolved, but unwritten.
      # This is the handover between working out what a loadout means and making
      # rows match it -- two jobs that used to be one recursive method that wrote
      # as it walked, which is why the rules could not be exercised without a
      # database and why the destructive cleanup sat in the middle of them.
      Slot = Struct.new(
        :name, :component, :children, :retain_only,
        :min_size, :max_size, :types, :sub_types, :port_tags, :required_tags, :flags
      )

      private def update_loadout(parent, loadout, cleanup: true)
        # The module-key derivation below only applies to a ship. A module's own
        # loadout, and every nested level, resolves without it.
        slots = resolve_loadout(loadout, model: (parent if parent.is_a?(Model)))

        persist_loadout(parent, slots, cleanup:)
      end

      # Nothing past here writes: the only database access is what it takes to
      # turn a key or a ref into a component.
      private def resolve_loadout(loadout, model: nil)
        entries = loadout["loadout"] || loadout["default_loadout"]

        entries.flat_map { |item| resolve_item(loadout, item, model:) }
      end

      private def resolve_item(loadout, item, model:)
        default_loadout = loadout["default_loadout"]&.find { |dl| dl["name"] == item["name"] }

        return [] if loadout_name_blacklisted?(item["name"], default_loadout)
        return [] if PLACEHOLDER_ITEMS.include?(item["key"].to_s.downcase)

        item = adopt_default_loadout(item, default_loadout)
        item = derive_module_key(item, model)

        component = resolve_component(item)

        if component&.hidden?
          return flatten_hidden(item, component) unless module_port?(item)

          children = promoted_slots(item, component, prefix: nil)
        end

        [
          Slot.new(
            name: item["name"].downcase,
            component:,
            children: without_itself(children || nested_slots(item, component), component),
            min_size: item["min_size"],
            max_size: item["max_size"],
            types: item["types"],
            sub_types: bomb_port_sub_types(item["sub_types"]),
            port_tags: item["port_tags"],
            required_tags: item["required_tags"],
            flags: item["flags"]
          )
        ]
      end

      # The ROC's loadout names its mining laser a second time below itself.
      private def without_itself(children, component)
        return children if component.nil?

        children.reject { |child| child.component == component }
      end

      # A hidden component is a container the game files ship as an item -- a
      # door that holds a cargo grid. It gets no hardpoint of its own; its
      # sub-hardpoints are promoted onto this level under a compound name, and
      # take what their port declares and what sits below them along: the
      # Cyclone's turret module is one, its gun port left without types took any
      # weapon, and the MT's racks came without their missiles.
      private def flatten_hidden(item, component)
        # Carried over deliberately: the hardpoint under the hidden component's
        # own name used to be looked up before the code knew the component was
        # hidden, and the id that collected protected the row from cleanup. So a
        # row left from a build where the component was not hidden survives,
        # still naming the component the flattening was meant to replace.
        promoted_slots(item, component, prefix: item["name"]) +
          [Slot.new(name: item["name"].downcase, retain_only: true, children: [])]
      end

      # A module slot is kept even when the part it ships with is hidden: the
      # F7C Hornet Mk II's centre bay comes with a cargo door the game files
      # file under doors, and flattening it took the slot every other centre
      # module fits into along with it. The door's grid sits below the slot.
      private def module_port?(item)
        Array(item["types"]).include?("Module")
      end

      private def promoted_slots(item, component, prefix:)
        nested_loadout = item["loadout"] || item["default_loadout"]
        # Read under this load's build rather than the ambient one: a loader can
        # be pointed at an environment without `ScData::Source.with` around it.
        declared = HardpointBuild.current(source).where(hardpoint_id: component.hardpoints.select(:id)).index_by(&:hardpoint_id)

        component.hardpoints.includes(:component).filter_map do |sub_hardpoint|
          nested = nested_entry(nested_loadout, sub_hardpoint)
          sub_component = sub_hardpoint.component || (resolve_component(nested) if nested)

          next if sub_component.blank?
          next if loadout_name_blacklisted?(sub_component.sc_key)

          facts = declared[sub_hardpoint.id] || sub_hardpoint
          # The ship's entry says what sits below only where it names the same
          # part; otherwise the part comes with its own.
          below = (nested if nested && resolve_component(nested) == sub_component) || {}

          Slot.new(
            name: [prefix, sub_hardpoint.sc_name].compact.join("-").downcase,
            component: sub_component,
            children: nested_slots(below, sub_component),
            min_size: facts.min_size,
            max_size: facts.max_size,
            types: facts.types,
            sub_types: facts.sub_types,
            port_tags: facts.port_tags,
            required_tags: facts.required_tags,
            flags: facts.flags
          )
        end
      end

      # The items loader cannot always resolve a hidden component's own
      # sub-hardpoints, so the loadout being walked is consulted to fill the gap.
      private def nested_entry(nested_loadout, sub_hardpoint)
        return if nested_loadout.blank?

        nested_loadout.find { |entry| entry["name"]&.downcase == sub_hardpoint.sc_name }
      end

      # Resolved by key alone when a key is present: a component is one row now,
      # and `version` says which build it was last seen in rather than which row
      # to use. A key that fails to resolve does not fall through to the ref.
      private def resolve_component(item)
        return if test_item_key?(item["key"])

        if item["key"].present?
          named = Component.find_by(sc_key: item["key"].downcase)
          replacement_for(named, item["ref"]) || named
        elsif item["ref"].present?
          Component.find_by(sc_ref: item["ref"])
        end
      end

      # Some entries name one part by key and another by ref. The key is the
      # better one where both are the same kind of part: a Razor EX's names its
      # own thrusters, the ref the base Razor's. Where the kinds differ the key
      # is a leftover: the Firebird's wing guns became gimbal mounts, the Titan
      # Renegade's missiles became cannons, and only the ref followed.
      private def replacement_for(named, ref)
        return if named.nil? || ref.blank? || named.sc_ref == ref

        referenced = Component.find_by(sc_ref: ref)
        referenced if referenced && referenced.component_type != named.component_type
      end

      private def test_item_key?(key)
        key.to_s.downcase.split("_").intersect?(TEST_ITEM_PARTS)
      end

      # Matched on the raw name, case-sensitively, while the row is keyed on the
      # downcased one -- so a default whose capitalisation differs is not
      # applied. Merged rather than assigned into: the parsed hash belongs to
      # the caller, and a nested level reads the adopted default off the copy.
      private def adopt_default_loadout(item, default_loadout)
        return item if item["key"].present? || default_loadout.blank?

        adopted = item.merge("key" => default_loadout["key"], "ref" => default_loadout["ref"])

        return adopted if default_loadout["default_loadout"].blank?

        adopted.merge("default_loadout" => default_loadout["default_loadout"])
      end

      # A module hardpoint the export names but does not key, whose component is
      # named after the ship carrying it.
      private def derive_module_key(item, model)
        return item if model.blank?
        return item if item["key"].present? || item["ref"].present?
        return item unless item["name"]&.end_with?("_module")

        derived_key = "#{model.sc_data_identifier}_module"

        return item unless Component.exists?(sc_key: derived_key)

        item.merge("key" => derived_key)
      end

      private def nested_slots(item, component = nil)
        return resolve_loadout(item) if item["loadout"].present? || item["default_loadout"].present?
        # An empty list says what sits there: nothing.
        return [] unless item["loadout"].nil? && item["default_loadout"].nil?

        own = part_default_loadout(component)
        own.present? ? resolve_loadout({"default_loadout" => own}) : []
      end

      # Parts that hold fitted gear and come with it: the Scorpius's remote
      # turret, an Idris's point-defence turrets. A ship that names one without
      # saying what sits in it gets what the part comes with, as in the game;
      # doors, relays and the rest carry defaults the ship pages have no use for.
      FITTED_DEFAULT_CATEGORIES = %w[turret weapon_mounts missile_racks].freeze

      # The part's own default loadout, from its parsed item.
      private def part_default_loadout(component)
        return if component.blank? || component.sc_key.blank?
        return unless FITTED_DEFAULT_CATEGORIES.include?(component.category)

        @part_default_loadouts ||= {}
        return @part_default_loadouts[component.sc_key] if @part_default_loadouts.key?(component.sc_key)

        @part_default_loadouts[component.sc_key] = load_item("items/#{component.sc_key.downcase}")&.dig("default_loadout")
      end

      private def persist_loadout(parent, slots, cleanup: true)
        persisted = slots.map { |slot| [slot, persist_slot(parent, slot)] }
        hardpoint_ids = persisted.filter_map(&:last)
        holding = persisted.filter_map { |slot, id| id if slot.retain_only || slot.children.present? }

        retire_absent_slots(parent, hardpoint_ids) if cleanup
        retire_slots_below(hardpoint_ids - holding)

        hardpoint_ids
      end

      # What the destroy became. A slot this build no longer names keeps its row
      # and loses its row for this build, which is what makes it retired -- so a
      # load of one environment stops reaching into what another one wrote, and
      # a `ModelPosition` pointing at a port survives a patch that dropped it.
      #
      # Scoped to this parent's own slots rather than going through
      # `retire_absent_builds`, which is global: `persist_loadout` runs once per
      # parent and again per nested level, so the unscoped version would retire
      # every other ship's build rows on the first call.
      #
      # `where.not(id: [])` is `1=1` here on purpose, matching the destroy it
      # replaces: a loadout that named nothing retires everything the parent had.
      # That is the opposite of `retire_absent`, which guards against it, because
      # there a run that loaded nothing would sweep a whole catalogue.
      private def retire_absent_slots(parent, hardpoint_ids)
        absent = parent.hardpoints.where(source: :game_files).where.not(id: hardpoint_ids)

        retired = HardpointBuild.current(source).where(hardpoint_id: absent.select(:id)).delete_all
        # A slot is cached with everything below it.
        parent.touch if retired.positive? && parent.is_a?(Hardpoint)
      end

      # A slot that names nothing below it any more. Its old ones are still in
      # this build when the build they were written for is loaded again.
      private def retire_slots_below(hardpoint_ids)
        below = Hardpoint.where(parent_type: "Hardpoint", parent_id: hardpoint_ids, source: :game_files)

        retired = HardpointBuild.current(source).where(hardpoint_id: below.select(:id)).delete_all
        Hardpoint.where(id: hardpoint_ids).find_each(&:touch) if retired.positive?
      end

      private def persist_slot(parent, slot)
        hardpoint = parent.hardpoints.find_or_initialize_by(sc_name: slot.name)

        return hardpoint.persisted? ? hardpoint.id : nil if slot.retain_only

        update_params = {source: :game_files, component: slot.component}
        hardpoint.carried_components = carried_components(slot)
        update_params[:types] = slot.types if slot.types.present?
        # Always written: a port a later build stops restricting has to lose the
        # restriction it had.
        update_params[:sub_types] = slot.sub_types.to_h
        update_params[:port_tags] = slot.port_tags if slot.port_tags.present?
        update_params[:required_tags] = slot.required_tags if slot.required_tags.present?
        update_params[:flags] = slot.flags if slot.flags.present?
        update_params.merge!(slot_sizes(slot))

        apply(hardpoint, update_params)

        # Dual-written from here: the row keeps the facts and the build row gets
        # a copy, so the reads can move over in their own step. Read off the
        # hardpoint rather than off `update_params`, because `group`, `category`
        # and `group_key` are derived by Hardpoint's `before_validation` and are
        # only correct once `apply` has saved.
        #
        # A `retain_only` slot returns above and gets no build row on purpose: it
        # exists to keep a leftover row alive through the cleanup, and it
        # describes a build where the component was not yet hidden. What that
        # should mean once the cleanup retires build rows instead of destroying
        # slots is a decision for that step, not this one.
        apply_build(hardpoint, HardpointBuild.facts_from(hardpoint))

        persist_loadout(hardpoint, slot.children) if slot.children.present?

        hardpoint.id
      end

      # What sits below a slot, for `Hardpoint#group`: the children are written
      # after their parent, so a first load could not read them back.
      private def carried_components(slot)
        slot.children.flat_map { |child| [child.component, *carried_components(child)] }.compact
      end

      # What is installed still sets the size the port is shown as, because the
      # declared bounds are not trustworthy enough to display -- the files carry
      # ports declared 0-0 with an S1 door sitting in them. The declaration is
      # only allowed to say what the installed item cannot: the floor a smaller
      # item would satisfy, and both bounds when nothing is installed at all.
      private def slot_sizes(slot)
        declared_min = slot.min_size.presence&.to_i
        declared_max = slot.max_size.presence&.to_i
        installed_size = slot.component&.size.presence&.to_i

        return {} if installed_size.blank? && declared_min.blank? && declared_max.blank?
        return {min_size: declared_min, max_size: declared_max} if installed_size.blank?

        floor = (declared_min if declared_min.present? && declared_min < installed_size)

        {min_size: floor || installed_size, max_size: installed_size}
      end

      # The game files give a bomb the sub type `Utility`, and every bomb port
      # asks for exactly that, so the catalogue had no sub type to list bombs
      # under. Renamed on the item and on the port alike, so a port still takes
      # what it took. Only under `Bomb`: a turret's `Utility` is a real one.
      BOMB_TYPE = "Bomb"
      GAME_BOMB_SUB_TYPE = "Utility"

      private def catalogue_sub_type(item)
        return item["sub_type"] unless item["type"] == BOMB_TYPE && item["sub_type"] == GAME_BOMB_SUB_TYPE

        BOMB_TYPE
      end

      private def bomb_port_sub_types(sub_types)
        return sub_types unless sub_types.is_a?(Hash) && sub_types[BOMB_TYPE].is_a?(Array)

        sub_types.merge(BOMB_TYPE => sub_types[BOMB_TYPE].map { |sub_type| (sub_type == GAME_BOMB_SUB_TYPE) ? BOMB_TYPE : sub_type })
      end

      private def loadout_name_blacklisted?(name, default_loadout = nil)
        blacklist = [
          "aegs_retaliator_door_cap_rear", "aegs_retaliator_door_cap_front", # Retaliator door caps
          "rsi_constellation_ph_baywall_right", "rsi_constellation_ph_baywall_left", # Constellation Pheonix bay walls
          "rsi_constellation_base_baywall_right", "rsi_constellation_base_baywall_left" # Constellation Base bay walls
        ]

        # Fuel pod consoles / refuel terminals: cosmetic Display items used to operate
        # refueling in-cabin; not useful as loadout entries.
        blacklist_patterns = [
          /\Ahardpoint_fuelpod_\d+_console\z/,
          /\Ahardpoint_console_catwalk\z/,
          /\Ahardpoint_refuel_console\z/
        ]

        if default_loadout.present?
          return blacklist.include?(default_loadout["key"]&.downcase) || blacklist.include?(default_loadout["ref"])
        end

        return true if name && blacklist_patterns.any? { |pattern| pattern.match?(name.downcase) }

        blacklist.include?(name&.downcase)
      end
    end
  end
end
