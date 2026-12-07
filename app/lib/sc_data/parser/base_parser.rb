module ScData
  module Parser
    class BaseParser
      attr_accessor :base_path, :export_path, :import_path, :definition_path, :translations

      COMMODITY_PREFIX = "items_commodities_"
      FOUNDRY_PATH = "Data/Libs/Foundry/Records"

      # In precedence order: a vector is served as it is and drawn at whatever
      # size a panel asks for, so it wins over the raster of the same icon.
      DRAWABLE_FORMATS = %w[svg png].freeze

      # What the export writes over a name nobody has authored yet: "PH", "PH -
      # hdh_boots_01_01_13", "PLACEHOLDER - SPV Jacket". Matched as a leading
      # word so a real name is never caught by it -- "PH-13" keeps its name,
      # and across the 7343 distinct names 4.10.1 resolves, these two markers
      # only ever introduce a record the game has not finished.
      PLACEHOLDER_NAME = /\A(ph|placeholder)(\s|\z)/i

      SCU_DIMENSIONS = 1.25

      CARGO_CONTAINER_DIMENSIONS = [
        {
          size: 32,
          dimensions: {
            x: 8 * SCU_DIMENSIONS,
            y: 2 * SCU_DIMENSIONS,
            z: 2 * SCU_DIMENSIONS
          }
        },
        {
          size: 24,
          dimensions: {
            x: 6 * SCU_DIMENSIONS,
            y: 2 * SCU_DIMENSIONS,
            z: 2 * SCU_DIMENSIONS
          }
        },
        {
          size: 16,
          dimensions: {
            x: 4 * SCU_DIMENSIONS,
            y: 2 * SCU_DIMENSIONS,
            z: 2 * SCU_DIMENSIONS
          }
        },
        {
          size: 8,
          dimensions: {
            x: 2 * SCU_DIMENSIONS,
            y: 2 * SCU_DIMENSIONS,
            z: 2 * SCU_DIMENSIONS
          }
        },
        {
          size: 4,
          dimensions: {
            x: 2 * SCU_DIMENSIONS,
            y: 2 * SCU_DIMENSIONS,
            z: 1 * SCU_DIMENSIONS
          }
        },
        {
          size: 2,
          dimensions: {
            x: 2 * SCU_DIMENSIONS,
            y: 1 * SCU_DIMENSIONS,
            z: 1 * SCU_DIMENSIONS
          }
        },
        {
          size: 1,
          dimensions: {
            x: 1 * SCU_DIMENSIONS,
            y: 1 * SCU_DIMENSIONS,
            z: 1 * SCU_DIMENSIONS
          }
        }
      ]

      def self.all(base_folder:, sc_version:, sc_environment:)
        ::ScData::Parser::ItemsParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::ManufacturersParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::ModelsParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::CommoditiesParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::EquipmentParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::BlueprintsParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::ContractsParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::FactionsParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::StarmapParser.new(base_folder:, sc_version:, sc_environment:).all
        ::ScData::Parser::MiningParser.new(base_folder:, sc_version:, sc_environment:).all

        write_manifest(base_folder:, sc_version:, sc_environment:)
      end

      # Written once, after every parser has run, rather than by each of them
      # on the way in. The checksum cannot be known until the last file is on
      # disk -- and `parsed_at` now means what it says, rather than when the
      # seventh parser started.
      #
      # `parser` is what a restamp of an unparsed tree hands over: the tree was
      # written by the parser its manifest names, not by this checkout's.
      def self.write_manifest(base_folder:, sc_version:, sc_environment:, parser: ::ScData::CodeDigest.parser)
        export_path = "#{base_folder}/parsed/#{sc_environment}"
        files = ::ScData::ParsedTree.files(export_path)

        # A manifest beside no files at all is worse than no manifest.
        # `ParsedStore#push` refuses to mirror an *empty* directory precisely so
        # that a fresh checkout cannot wipe the bucket -- and a lone
        # `version.json` is not empty, so it walks straight past that guard and
        # deletes every remote payload file instead.
        raise ::ScData::ParsedTree::Empty, "no parsed files at #{export_path}" if files.empty?

        File.write("#{export_path}/#{::ScData::ParsedTree::MANIFEST}", JSON.pretty_generate({
          version: sc_version,
          environment: sc_environment,
          parsed_at: Time.now.utc.iso8601,
          checksum: ::ScData::ParsedTree.checksum(export_path, files),
          parser:
        }))
      end

      def initialize(base_folder:, sc_version:, sc_environment:)
        self.base_path = "#{base_folder}/raw/#{sc_version}"
        self.export_path = "#{base_folder}/parsed/#{sc_environment}"
        self.import_path = "#{base_path}/#{FOUNDRY_PATH}"
        self.definition_path = "#{base_path}/Data"
        self.translations = parse_translations

        FileUtils.mkdir_p(export_path) unless File.directory?(export_path)
      end

      # A slot's `otherLocationFilter` inlines a whole copy of each sibling slot
      # it excludes, and those copies inline theirs. Each slot is also listed in
      # its own right, so the copies say nothing new, but they took one 5.0.0
      # generator to 4.9 GB and would count an award once per copy.
      private def load_contract_generators
        load_data("contracts/contractgenerator", without: %w[otherLocationFilter])
      end

      private def load_data(path, without: nil)
        Dir.glob("#{import_path}/#{path}/**/*.xml").map do |file|
          data = Hash.from_xml(without ? ScData::Parser::PrunedXml.read(file, without:) : File.read(file))
          key = data.keys.first.split(".").last
          values = data.values.first

          {
            key:,
            values:
          }
        end
      end

      private def load_scripts_data(path)
        data = Hash.from_xml(File.read("#{definition_path}/#{path}"))
        key = data.keys.first.split(".").last
        values = data.values.first

        {
          key:,
          values:
        }
      rescue Errno::ENOENT => _e
        nil
      end

      private def save_items(items, folder:, key: :key, prefix: nil)
        return if items.blank?

        items_path = "#{export_path}/#{folder}"

        clear_once(items_path)

        FileUtils.mkdir_p(items_path) unless File.directory?(items_path)

        items.each do |item|
          item[:icon] = asset_path(item[:icon]) if item[:icon].present?

          file_name = [prefix, item[key].downcase].compact.join("_")

          p "Duplicate key: #{file_name}" if File.exist?("#{items_path}/#{file_name}.json")

          File.write("#{items_path}/#{file_name}.json", JSON.pretty_generate(item))
        end
      end

      # Records name their artwork as a path into the game files -- "UI/
      # SharedAssets/ManufacturerLogos/Talon_256.tif" -- and the export ships
      # the picture beside it under the same name. The referenced ones come to
      # about 2 MB all told, against 128 MB for the asset trees they sit in, so
      # they are carried into the parsed tree here rather than fetched from the
      # bucket every time data is loaded.
      #
      # The written path mirrors the one the record names, extension aside, so
      # a loader can find it from what the record already stores.
      #
      # Emptied per source folder rather than per icons root, because every
      # catalogue writes into the same root: clearing that would leave whichever
      # parser ran last as the only one with artwork. The folders themselves do
      # not overlap -- manufacturer logos live under ManufacturerLogos, the two
      # the overrides name under textures/vector/general/brandlogos, commodity
      # icons elsewhere under textures/vector -- so each is still swept of what
      # its own records stopped naming. A second catalogue naming a folder one
      # already writes would wipe the other's files.
      private def save_icon(icon_path, clear: true)
        icon_path = asset_path(icon_path)
        source = raw_asset(icon_path)

        return if source.blank?

        target = "#{export_path}/icons/#{icon_path.sub(/\.\w+\z/, File.extname(source).downcase)}"

        clear_once(File.dirname(target)) if clear

        FileUtils.mkdir_p(File.dirname(target))

        FileUtils.cp(source, target)

        target
      end

      # Matched without the extension and without case: the records were
      # written against the source art, so they name .tif where the export
      # ships .png, and neither side agrees on capitalisation.
      private def raw_asset(icon_path)
        return if icon_path.blank?

        raw_assets[icon_path.downcase.sub(/\.\w+\z/, "")]
      end

      # The records do not agree on which separator an asset path uses: a few
      # dozen of the paint swatches name theirs with backslashes, and every
      # other record in the same folder names the same folder with slashes.
      # Both the lookup here and the path a record keeps have to be the one the
      # file system uses, or the artwork is copied under a name no glob can
      # match and the record points at nothing. Thirty-six paints had no swatch
      # for that reason.
      private def asset_path(path)
        path&.tr("\\", "/")
      end

      # Only what a browser can draw. The export also carries the CryEngine
      # textures each of these was made from -- leftovers from the first run of
      # it -- and copying one of those into the parsed tree would leave a
      # record pointing at a file nothing can render.
      #
      # The export ships a raster of every vector beside it under the same name,
      # so an entry is claimed in DRAWABLE_FORMATS order and never overwritten.
      # Globbing both formats at once left the pick to the case of the filename --
      # `**` sorts a directory at a time, so Inv_Icon_Gold.svg lost to
      # inv_icon_gold.png while icon_brand_aegis.svg won.
      private def raw_assets
        @raw_assets ||= DRAWABLE_FORMATS.each_with_object({}) do |format, assets|
          Dir.glob("#{base_path}/Data/**/*.#{format}").each do |file|
            assets[file.delete_prefix("#{base_path}/Data/").downcase.sub(/\.\w+\z/, "")] ||= file
          end
        end
      end

      # Writing is otherwise additive: a record the game files stopped carrying
      # keeps the file an earlier run wrote for it, and every later step reads
      # it back as part of the build -- which is what a loader retiring absent
      # records cannot see past.
      #
      # Emptied on the first write of a run rather than per call, because
      # `items` and `models` are filled by several passes and the later ones
      # must not wipe the earlier ones. That first write is also past the blank
      # check, so a pass that parsed nothing leaves what is on disk alone.
      private def clear_once(items_path)
        @cleared_paths ||= Set.new

        return unless @cleared_paths.add?(items_path)

        FileUtils.rm_rf(items_path)
      end

      private def parse_translations
        load_ini_file("#{base_path}/Data/Localization/english/global.ini")
      end

      # Cosmetic and prop entities, matched on whole key parts. Keep terms out
      # that can name real equipment: "interior" used to be here and silently
      # dropped the Ironclad's interior remote turrets (a tractor-beam arm and a
      # gun turret), while the interior props it was aimed at don't live under
      # the scanned `scitem/{ships,vehicles}` folders anyway.
      private def blacklisted_item_key?(key)
        [
          "camera", "panel", "animated", "light", "decal", "sensor", "button",
          "handle", "dashboard", "seataccess", "screen", "hud", "helper", "oc", "escape", "esc",
          "barrel", "firingmechanism", "powerarray", "ventilation", "mfd"
        ].any? do |filter|
          key.downcase.split("_").any? { |part| part == filter }
        end
      end

      private def translate(key)
        return nil if key.blank?
        return nil if key == "@LOC_EMPTY"

        return translations.dig(key.delete("@")) if key.starts_with?("@")

        key
      end

      # Localisation keys are declared in mixed case, and a key whose string has
      # a plural form carries a ",P" marker that the records referring to it do
      # not. `translate` matches exactly, which is right for the keys spelled
      # the same on both sides -- and misses, silently, every
      # `@crafting_ui_slotname_*` and `@StatName_GPP_*`: all 73 slot names and
      # 24 of the 29 crafted properties in 4.10.1 are declared one of those two
      # ways.
      private def normalized_translations
        @normalized_translations ||= translations.each_with_object({}) do |(key, value), index|
          index[key.sub(/,P\z/, "").downcase] = value
        end
      end

      private def localization_key(key)
        key.to_s.delete("@").sub(/,P\z/, "").downcase
      end

      private def localize(key)
        return if key.blank?

        value = normalized_translations[localization_key(key)]

        return if value.blank? || value == "@LOC_EMPTY"

        value.gsub('\\n', "\n").strip
      end

      # The key a commodity row carries, read off the display name an entity or
      # a resource states -- nil for anything that is not a commodity.
      private def commodity_key(display_name)
        key = localization_key(display_name)

        key if key.start_with?(COMMODITY_PREFIX)
      end

      # What a record's display name resolves to. `localize` answers the index
      # and nothing else, so the fallback is what makes this a safe swap for
      # `translate`: whatever that resolved, this still resolves, and the index
      # only adds the keys it could not match. A record may also write the
      # finished string where a key belongs, which `translate` passes on
      # unchanged -- 4.10.1 does it once, for a mission Prospector that lives
      # outside the folders any parser here scans.
      #
      # Names only. A description read this way would arrive with its "\n"
      # markers already turned into newlines, which is a different string from
      # the one the export writes and the one every parsed tree so far records
      # -- 3019 of them, and `describe` parses the prose it returns.
      private def localize_name(key)
        name = localize(key) || translate(key)

        return if PLACEHOLDER_NAME.match?(name.to_s)

        name
      end

      private def load_ini_file(path)
        data = {}

        File.foreach(path, encoding: "bom|UTF-8") do |line|
          line = line.encode("UTF-8", invalid: :replace, undef: :replace).chomp

          unless /^\#/.match?(line)
            if /^([^=]+?)\s*=\s*(.*?)\s*$/.match?(line)
              param, val = line.split(/\s*=\s*/, 2)

              var_name = param.to_s.chomp.strip
              val = val.chomp.strip

              data[var_name] = val
            end
          end
        end

        data
      end

      # A port and the item that fits it name the same tag, but not in the same
      # spelling: the Retaliator's front rack carries `$Retaliator_BombRack_Front`
      # and requires `Retaliator_BombRack_Front`, while the port it fits is the
      # other way round. The `$` marks a tag as taking part in matching rather
      # than being part of the tag, so it is dropped -- left on, the two sides
      # never compare equal. Flags are the same shape (`$uneditable`).
      private def normalize_tags(value)
        value.to_s.split.map { |tag| tag.delete_prefix("$") }.uniq
      end

      # A port names the types it takes and, for some, which of that type's sub
      # types: an Arrow's gun port takes a `WeaponGun` that is a `Gun`, which a
      # rocket pod, a `WeaponGun` too, is not. Takes `[type, sub_types]` pairs
      # and keeps only the restricted types; a type the port also names without
      # sub types takes any of them.
      private def port_sub_types(pairs)
        pairs.group_by(&:first).each_with_object({}) do |(type, entries), index|
          sub_types = entries.map(&:last)
          next if type.blank? || sub_types.any?(&:empty?)

          index[type] = sub_types.flatten.uniq
        end
      end

      # The same, read off an entity record's `SItemPortDefTypes`.
      private def port_def_sub_types(types)
        port_sub_types(Array.wrap(types).compact.map do |type|
          [type["Type"], Array.wrap(type.dig("SubTypes", "Enum")).filter_map { |sub_type| value_or_nil(sub_type["value"]) }]
        end)
      end

      # Every round the game defines, ship and personal alike, by record ref.
      private def ammo_params
        @ammo_params ||= Dir.glob("#{import_path}/ammoparams/**/*.xml").each_with_object({}) do |file, index|
          values = Hash.from_xml(File.read(file)).values.first
          ref = values.is_a?(Hash) ? values["__ref"] : nil

          index[ref] = values if ref.present?
        end
      end

      private def value_or_nil(value)
        if value == "<= PLACEHOLDER =>" ||
            value == "UNDEFINED" ||
            value == "00000000-0000-0000-0000-000000000000" ||
            value.blank?
          return nil
        end

        value
      end
    end
  end
end
