# frozen_string_literal: true

module ScData
  # The maps a ship's textured holo can be repainted with: per paint a base
  # colour and an occlusion/roughness/metallic WebP beside `flight_textured.glb`,
  # listed in `flight_textured.json` under the palette's slug, and for a paint
  # with artwork of its own a stencil sheet. Each lands on the ship's paints that
  # the palette stands for.
  #
  # The lite export has a smaller atlas, so `flight_textured_lite.json` lists
  # maps of its own. Either set paints its variant's extended and landed holos
  # too: every pose shares the one atlas.
  #
  # Which paints a palette stands for is PalettePaints'. A palette that is a
  # variant's own colours -- the Gladius Valiant is the Gladius in
  # `paint_gladius_valiant` -- gives that variant the base ship's textured holos
  # and hull, and the maps as its own.
  class TexturedPaintsImport
    # Listing => {attachment => the manifest key naming its file}. Only the base
    # colour, listed first, is required: without it a paint has nothing to show.
    LISTINGS = {
      "flight_textured.json" => {holo_texture: "base", holo_texture_orm: "orm", holo_texture_stencil: "stencil"},
      "flight_textured_lite.json" => {holo_texture_lite: "base", holo_texture_orm_lite: "orm", holo_texture_stencil_lite: "stencil"}
    }.freeze

    # Listing => the holos its maps fit.
    HOLOS = {
      "flight_textured.json" => %i[holo_textured extended_holo_textured landed_holo_textured],
      "flight_textured_lite.json" => %i[holo_textured_lite extended_holo_textured_lite landed_holo_textured_lite]
    }.freeze

    # What a liveried variant takes from its base ship rather than its own
    # export: the loadout preview mounts its parts on the base ship's hull.
    BASE_SHIP_FIELDS = (HOLOS.values.flatten + Model::LOADOUT_PREVIEW_ATTACHMENT_NAMES).freeze

    def initialize(store, logger:)
      @store = store
      @logger = logger
    end

    # False when a map did not come down, so the caller retries the ship.
    def call(model, path, files)
      LISTINGS.map { |name, fields| import(model, path, files, name, fields) }.all?
    end

    private def import(model, path, files, name, fields)
      return true unless files.key?(name)

      listing = fetch_listing(path, name)
      return false if listing.nil?

      complete = true
      palettes = listing.fetch("paints", {})
      paints = PalettePaints.new(model, palettes)

      palettes.each do |slug, entry|
        maps = maps_for(entry, files, fields)

        unless maps.key?(fields.keys.first)
          @logger.call(:warn, "#{path}/#{name}: paint #{slug} names no listed map")
          next
        end

        records = paints.paints(slug)

        if records.empty?
          records = paints.liveries(slug)

          if records.empty?
            @logger.call(:info, "#{path}/#{name}: paint #{slug} matches no paint of #{model.slug}")
            next
          end

          share_holos(model, records, HOLOS.fetch(name))
          share_hull(model, records)
        end

        maps.each do |field, (file_name, md5)|
          stale = records.reject { |record| current?(record.public_send(field), md5) }
          next if stale.empty?

          complete &= attach(stale, field, path, file_name, md5)
        end

        settle_stencil(records, fields.key("stencil"), entry, maps, "#{path}/#{name}", slug)
      end

      complete
    end

    # A palette that names no sheet takes back one an earlier export or another
    # palette left on the paint: artwork is only right on its own base colour. A
    # sheet named but not published says nothing about the one already there.
    private def settle_stencil(records, field, entry, maps, listing, slug)
      if entry["stencil"].present?
        @logger.call(:warn, "#{listing}: paint #{slug} names stencil #{entry["stencil"]}, which is not published") unless maps.key?(field)
      else
        records.each { |record| record.public_send(field).detach if record.public_send(field).attached? }
      end
    end

    private def fetch_listing(path, name)
      file = @store.fetch(path, name)
      JSON.parse(file.read)
    rescue => e
      @logger.call(:warn, "#{path}/#{name} could not be read: #{e.class}: #{e.message}")
      nil
    ensure
      file&.close!
    end

    # Attachment => [file name, md5], for the maps the listing has.
    private def maps_for(entry, files, fields)
      fields.each_with_object({}) do |(field, key), maps|
        name = entry[key]
        md5 = files.dig(name, "md5") if name.present?
        maps[field] = [name, md5] if md5
      end
    end

    private def attach(records, field, path, name, md5)
      file = @store.fetch(path, name)

      if Digest::MD5.file(file.path).hexdigest != md5
        @logger.call(:warn, "#{path}/#{name} does not match its listed md5, skipped")
        return false
      end

      # One upload shared by every paint the palette stands for.
      blob = ActiveStorage::Blob.create_and_upload!(io: file, filename: name)
      records.each { |record| record.update!(field => blob) }

      true
    rescue => e
      @logger.call(:warn, "#{path}/#{name} could not be fetched: #{e.class}: #{e.message}")
      false
    ensure
      file&.close!
    end

    # The base ship's blobs, shared rather than copied.
    private def share_holos(model, variants, fields)
      fields.each do |field|
        blob = model.public_send(field).blob
        next if blob.nil?

        variants.each do |variant|
          variant.update!(field => blob) unless variant.public_send(field).blob == blob
        end
      end
    end

    # The hull-level ports sit where the base ship's do, so a variant's own
    # transforms win where it has them: below a stock part they are that part's
    # ports, and the Gladius Pirate's racks carry more missiles.
    private def share_hull(model, variants)
      share_holos(model, variants, Model::LOADOUT_PREVIEW_ATTACHMENT_NAMES)

      variants.each do |variant|
        ["", *Model::HULL_POSES.map { |pose| "#{pose}_" }].each do |prefix|
          transforms = :"#{prefix}hardpoint_transforms"
          doors = :"#{prefix}holo_doors"

          variant.update!(transforms => model.public_send(transforms)) if variant.public_send(transforms).nil? && model.public_send(transforms)
          # The doors are parts of the hull holo, so a variant shown with the
          # base ship's hull opens the base ship's doors.
          variant.update!(doors => model.public_send(doors)) if variant.public_send(doors).nil? && model.public_send(doors)
        end
      end
    end

    # The blob row is written before its bytes go up; see RenderImport#stored?.
    private def current?(attachment, md5)
      blob = attachment.blob
      return false if blob.nil?

      blob.checksum.unpack1("m0").unpack1("H*") == md5 && blob.service.exist?(blob.key)
    end
  end
end
