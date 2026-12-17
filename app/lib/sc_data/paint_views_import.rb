# frozen_string_literal: true

module ScData
  # Attaches each paint's renders: a folder per palette under `paints/`, named
  # like the ship's own renders, landing on the paints the palette stands for in
  # `flight_textured.json`.
  #
  # A paint keeps the digest of its palette's files, so a run skips one it has
  # already taken in unless it compares every render, as syncing one ship does.
  class PaintViewsImport
    include RenderImport

    FOLDER = "paints/"
    PALETTES = "flight_textured.json"

    def initialize(store, logger:, restore_detached:, compare_all:)
      @store = store
      @logger = logger
      @restore_detached = restore_detached
      @compare_all = compare_all
    end

    # False when a render did not come down, so the caller retries the ship.
    def call(model, path, files)
      folders = folders_in(files)
      return true if folders.empty?

      palettes = fetch_palettes(path, files)
      return false if palettes.nil?

      paints = PalettePaints.new(model, palettes)
      claimed = Set.new
      complete = true

      folders.each do |slug, renders|
        unless palettes.key?(slug)
          log(:warn, "#{path}/#{FOLDER}#{slug}: no palette #{slug} in #{PALETTES}")
          next
        end

        records = paints.paints(slug)

        if records.empty?
          log(:info, "#{path}/#{FOLDER}#{slug}: matches no paint of #{model.slug}")
          next
        end

        records.each do |paint|
          # Two folders taking turns on one paint would replace its renders on
          # every run.
          unless claimed.add?(paint.id)
            log(:warn, "#{path}/#{FOLDER}#{slug}: #{paint.slug} is taken by another palette, skipped")
            next
          end

          # Without the views kept as uploaded by hand, so detaching one changes
          # the digest and the next run fills it.
          own = renders.reject { |name, _| by_hand?(paint, name) }
          digest = Digest::MD5.hexdigest(own.sort.to_json)
          next if !@compare_all && paint.views_digest == digest

          fields = import(@store, paint, path, digest, listing: {"files" => own})
          complete &&= paint.views_digest == digest
          log(:info, "attached #{model.slug} paint #{paint.slug}: #{fields.join(", ")}") if fields.any?
        end
      end

      complete
    end

    # Until the export rendered paints, their views were only ever uploaded by
    # hand. One the import has never recorded is such an upload, and stays
    # until it is detached.
    private def by_hand?(paint, name)
      field = field_for(name)

      field.present? && paint.public_send(field).attached? && !paint.view_md5s.key?(field)
    end

    # Palette slug => {file name => listing entry}, for the files in its folder.
    private def folders_in(files)
      files
        .select { |name, _| name.start_with?(FOLDER) }
        .group_by { |name, _| name.delete_prefix(FOLDER).split("/").first }
        .transform_values(&:to_h)
    end

    private def fetch_palettes(path, files)
      return {} unless files.key?(PALETTES)

      file = @store.fetch(path, PALETTES)
      JSON.parse(file.read).fetch("paints", {})
    rescue => e
      log(:warn, "#{path}/#{PALETTES} could not be read: #{e.class}: #{e.message}")
      nil
    ensure
      file&.close!
    end

    private def field_for(name)
      field = ShipViewFields.field_for(name)

      field if ModelPaint::VIEW_ATTACHMENT_NAMES.include?(field&.to_sym)
    end

    private def render_metadata(paint, field)
      paint.trimmed_attachment_names.include?(field.to_s) ? {trimmed: true} : {}
    end

    private def render_md5s_column = :view_md5s

    private def render_digest_column = :views_digest

    private def restore_detached? = @restore_detached

    private def log(level, message)
      @logger.call(level, message)
    end
  end
end
