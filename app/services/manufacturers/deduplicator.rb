# frozen_string_literal: true

module Manufacturers
  # Collapses the manufacturers the sc_data loader duplicated before it learned
  # to reuse a name it already has.
  #
  # The export labels several records with another manufacturer's name -- four
  # of its codes resolve to "Aegis Dynamics" -- and the loader only matched a row
  # without an sc_ref, so every new ref minted a row. The parser no longer
  # produces those names and the loader no longer creates the rows, but the ones
  # already in the table have to be brought together, and the loader never
  # rewrites `name` so they cannot fix themselves.
  #
  # A second kind no grouping can see: the same company under two codes and two
  # names, where neither the code nor the slug they produce match. The RSI matrix
  # calls Musashi Industrial & Starflight Concern "MISC" while the export files
  # it under "MIS", so the two rows share nothing to group on and have to be
  # named as a pair.
  class Deduplicator
    # Tables carrying `manufacturer_id`. Checked against the schema on the way in
    # so a table added later fails loudly here rather than quietly orphaning its
    # rows.
    ASSOCIATED_MODELS = [
      Model, Component, ComponentBuild, EquipmentBuild, ModelModule
    ].freeze

    # Models that still have the column but no longer read it. Their rows take
    # the manufacturer from a table above, so repointing them would only touch
    # a value nothing serves.
    RETIRED_COLUMN_MODELS = [Equipment].freeze

    Result = Struct.new(:renamed, :dropped, :aliased, :merged, :released, :abandoned, :icons_cleared)

    def initialize(
      corrections: {},
      dropped_codes: [],
      aliased_codes: {},
      misfiled_slugs: [],
      abandoned_slugs: [],
      placeholder_icon: nil,
      placeholder_icon_keepers: [],
      logger: nil
    )
      @corrections = corrections
      @dropped_codes = dropped_codes
      @aliased_codes = aliased_codes
      @misfiled_slugs = misfiled_slugs
      @abandoned_slugs = abandoned_slugs
      @placeholder_icon = placeholder_icon
      @placeholder_icon_keepers = placeholder_icon_keepers
      @logger = logger
    end

    # All or nothing. The phases feed each other -- a correction takes a row out
    # of a group before the merge looks at it -- so a failure partway through
    # would leave some names corrected, some placeholders gone and some collisions
    # still standing, which is a worse table to recover from than the one we
    # started with. Nothing here is undoable once committed.
    #
    # The aliases go before the slug merge so a pair named there is settled while
    # both rows are still identified by their own code, rather than depending on
    # which of them a slug group would have left standing.
    #
    # requires_new so it is a savepoint inside a surrounding transaction: #plan
    # wraps it in one to roll the whole thing back, and the tests run in one.
    def call
      @result = Result.new(*Result.members.map { [] })

      assert_every_association_covered!

      Manufacturer.transaction(requires_new: true) do
        apply_corrections
        drop_records
        release_misfiled_equipment
        drop_abandoned_rows
        clear_placeholder_icons
        merge_aliases
        merge_collisions
      end

      @result
    end

    # Reports what #call would do, so the same decisions can be reviewed on
    # production before anything is destroyed.
    #
    # Really runs it and rolls back, rather than projecting the outcome: the
    # steps feed each other -- renaming MXOX is what takes it out of the Aegis
    # group before the merge looks -- and a projection that read the table as it
    # stands would report a merge that never happens. Rollback also means the
    # attachment purges that follow a destroy never commit.
    def plan
      lines = []
      summary = {}

      Manufacturer.transaction do
        before = Manufacturer.count

        # A copy rather than a second list of the options, so a rehearsal cannot
        # run with fewer phases than the real thing.
        rehearsal = dup
        rehearsal.logger = ->(message) { lines << message }
        result = rehearsal.call

        summary = {
          before:,
          after: Manufacturer.count,
          orphaned: ASSOCIATED_MODELS.sum { |model| model.where(manufacturer_id: nil).count },
          renamed: result.renamed,
          dropped: result.dropped,
          aliased: result.aliased,
          merged: result.merged,
          released: result.released,
          abandoned: result.abandoned,
          icons_cleared: result.icons_cleared
        }

        raise ActiveRecord::Rollback
      end

      summary.merge(log: lines)
    end

    # The winner keeps the row: whatever an admin curated outweighs what the
    # export can rebuild, so an rsi_id or an uploaded logo wins before row count
    # does, and age only breaks a remaining tie.
    def self.pick_winner(manufacturers)
      manufacturers.min_by do |manufacturer|
        [
          manufacturer.rsi_id.present? ? 0 : 1,
          manufacturer.logo.attached? ? 0 : 1,
          -association_count(manufacturer),
          manufacturer.created_at || Time.zone.at(0)
        ]
      end
    end

    def self.association_count(manufacturer)
      ASSOCIATED_MODELS.sum { |model| model.where(manufacturer_id: manufacturer.id).count }
    end

    protected attr_writer :logger

    private def apply_corrections
      @corrections.each do |code, name|
        manufacturer = Manufacturer.find_by(code:)

        next if manufacturer.blank? || manufacturer.name == name

        log "renaming #{code} from #{manufacturer.name.inspect} to #{name.inspect}"

        manufacturer.update!(name:)
        @result.renamed << code
      end
    end

    # Only ever removes a row nothing points at. These records are placeholders
    # the export copied from another manufacturer, but a row that somehow
    # acquired items is a row somebody is using -- it is left alone and reported
    # rather than deleted.
    private def drop_records
      Manufacturer.where(code: @dropped_codes).find_each do |manufacturer|
        drop_unless_kept(manufacturer, manufacturer.code, @result.dropped, referenced_reason(manufacturer))
      end
    end

    private def drop_unless_kept(manufacturer, label, bucket, reason)
      if reason
        log "keeping #{label}: #{reason}"
        return
      end

      log "dropping #{label}"

      manufacturer.destroy!
      bucket << label
    end

    private def referenced_reason(manufacturer)
      count = self.class.association_count(manufacturer)

      "#{count} records still point at it" if count.positive?
    end

    # Equipment a load filed under a row by accident: a record naming no maker
    # used to look its manufacturer up by a nil ref, which matched the first
    # curated row. Nothing the export says connects them, so the items go back to
    # having no maker rather than moving to another row.
    #
    # A row carrying an sc_ref is one the export really does point at, so its
    # items are left alone even if a slug listed here comes to belong to one.
    private def release_misfiled_equipment
      Manufacturer.where(slug: @misfiled_slugs, sc_ref: nil).find_each do |manufacturer|
        released = EquipmentBuild.where(manufacturer_id: manufacturer.id)
          .update_all(manufacturer_id: nil, updated_at: Time.current)

        log "releasing #{released} equipment records from #{manufacturer.slug}"

        @result.released << manufacturer.slug
      end
    end

    # Rows from before the export, under a name it has since replaced. They have
    # no code, so `dropped_codes` cannot name them.
    #
    # Anything somebody could have curated keeps the row: the RSI sync matches on
    # rsi_id and would recreate it, and uploaded art or written text is not ours
    # to discard.
    private def drop_abandoned_rows
      Manufacturer.where(slug: @abandoned_slugs).find_each do |manufacturer|
        drop_unless_kept(manufacturer, manufacturer.slug, @result.abandoned, abandoned_row_keeper(manufacturer))
      end
    end

    private def abandoned_row_keeper(manufacturer)
      referenced_reason(manufacturer) || curated_reason(manufacturer)
    end

    private def curated_reason(manufacturer)
      return "it carries code #{manufacturer.code}" if manufacturer.code.present?
      return "it carries an sc_ref" if manufacturer.sc_ref.present?
      return "it carries an rsi_id" if manufacturer.rsi_id.present?
      return "it carries an uploaded logo" if manufacturer.logo.attached?
      return "it carries an uploaded icon" if manufacturer.icon_overridden?
      return "it carries a description" if manufacturer.description.present?
      return "it carries a known_for" if manufacturer.known_for.present?

      "it names a shipyard location" if manufacturer.shipyard_location_id.present?
    end

    # The export points several makers at its question-mark placeholder, and a
    # placeholder is worse than no logo: without one a card shows the code. The
    # parser no longer reads the path, and the loader never blanks an icon, so
    # the copies already attached are taken off here.
    private def clear_placeholder_icons
      return if @placeholder_icon.blank?

      Manufacturer.where(icon_path: @placeholder_icon, icon_overridden: false).find_each do |manufacturer|
        next if @placeholder_icon_keepers.include?(manufacturer.code)

        label = manufacturer.code || manufacturer.slug

        log "clearing the placeholder icon from #{label}"

        purge_icon_after_commit(manufacturer)
        manufacturer.update!(icon_path: nil)

        @result.icons_cleared << label
      end
    end

    # After the commit, because a purge job running sooner still sees the
    # attachment and quietly gives up, and a dry run must not enqueue one at all.
    private def purge_icon_after_commit(manufacturer)
      return unless manufacturer.icon.attached?

      blob = manufacturer.icon.blob

      manufacturer.icon.detach

      ActiveRecord.after_all_transactions_commit { blob.purge_later }
    end

    # Grouped by slug rather than by name, because the table holds both kinds of
    # duplicate and the slug is the one that matters: it is what the public API
    # and the filters identify a manufacturer by, so two rows sharing one are
    # already ambiguous. Exact-name pairs ("Aegis Dynamics" four times) and the
    # spelling variants that collapse to the same slug ("Basilisk " and
    # "Basilisk", "GYSON INC" and "Gyson Inc.") both come out here.
    private def merge_collisions
      colliding_slugs.each do |slug|
        manufacturers = Manufacturer.where(slug:).to_a
        winner = self.class.pick_winner(manufacturers)

        log "#{slug}: keeping #{winner.name.inspect} " \
            "code=#{winner.code.inspect} rsi=#{winner.rsi_id.inspect} " \
            "records=#{self.class.association_count(winner)}"

        (manufacturers - [winner]).each do |loser|
          log "  merging #{loser.name.inspect} code=#{loser.code.inspect} " \
              "(#{self.class.association_count(loser)} records move across)"

          absorb(loser, winner)
        end

        normalize_name(winner)

        @result.merged << slug
      end
    end

    # The pairs no grouping finds: one company the RSI matrix and the export
    # spell differently enough that neither the code nor the slug matches --
    # "MISC" against "MIS", `misc` against `musashi-industrial-starflight-concern`.
    #
    # The pair is directed rather than scored, unlike a slug group: the target
    # code names the row that survives, so the slug the public API and every
    # saved filter already use stays put. Left to #pick_winner the export row
    # could take a pair whose curated side happens to carry no rsi_id, and the
    # manufacturer would change its public identifier as a side effect of a
    # cleanup.
    private def merge_aliases
      @aliased_codes.each do |from_code, to_code|
        loser = Manufacturer.find_by(code: from_code)

        next if loser.blank?

        winner = Manufacturer.find_by(code: to_code)

        # Reported rather than skipped quietly: a pair pointing at a code the
        # table does not carry is a stale entry, and the row it names is sitting
        # there as a duplicate in the meantime.
        if winner.blank?
          log "keeping #{from_code}: no row carries #{to_code}"
          next
        end

        next if winner == loser

        log "#{from_code} -> #{to_code}: keeping #{winner.name.inspect} " \
            "(#{self.class.association_count(loser)} records move across)"

        # The next load would not recognise the ref that is lost here.
        if winner.sc_ref.present? && loser.sc_ref.present? && winner.sc_ref != loser.sc_ref
          log "  WARNING: #{to_code} keeps its sc_ref, so #{loser.sc_ref} from #{from_code} is dropped"
        end

        absorb(loser, winner)

        @result.aliased << from_code
      end
    end

    private def absorb(loser, winner)
      adopt_export_identity(loser, winner)
      repoint(loser, winner)
      loser.reload.destroy!
    end

    # The export's half of the identity moves across before the row goes, because
    # `sc_ref` is what the next sc_data load matches on: a merge that dropped it
    # would leave the export's record matching nothing, and the very next import
    # would mint the duplicate again. Everything else the load rebuilds from the
    # export -- the icon path is written on every run -- but the icon itself is
    # carried anyway so the manufacturer is not left without a picture until then.
    #
    # Only ever fills a blank, the same rule the loader follows: the winner is the
    # curated row, and what an admin put there outlives the export.
    private def adopt_export_identity(loser, winner)
      updates = {}
      updates[:sc_ref] = loser.sc_ref if winner.sc_ref.blank? && loser.sc_ref.present?
      updates[:icon_path] = loser.icon_path if winner.icon_path.blank? && loser.icon_path.present?

      winner.update!(updates) if updates.present?

      return if winner.icon.attached? || !loser.icon.attached?

      # Moved rather than re-attached from the same blob: the destroy purges what
      # the loser still holds, and two attachments sharing one blob would have it
      # delete the file the winner now points at.
      loser.icon.attachment.update!(record: winner)
    end

    # The surviving row is the curated one, which is not necessarily the one
    # spelled properly -- three of the pairs differ only by a trailing space.
    private def normalize_name(winner)
      stripped = winner.name&.strip

      return if stripped.blank? || stripped == winner.name

      log "trimming #{winner.name.inspect} to #{stripped.inspect}"

      winner.update!(name: stripped)
    end

    private def repoint(loser, winner)
      ASSOCIATED_MODELS.each do |model|
        model.where(manufacturer_id: loser.id).update_all(manufacturer_id: winner.id)
      end
    end

    private def colliding_slugs
      Manufacturer.where.not(slug: nil).group(:slug).having("count(*) > 1").count.keys
    end

    # `dependent: :nullify` on an association nobody declared does nothing, so a
    # table missing from ASSOCIATED_MODELS would lose its manufacturer silently.
    private def assert_every_association_covered!
      covered = (ASSOCIATED_MODELS + RETIRED_COLUMN_MODELS).map(&:table_name).to_set
      actual = Manufacturer.connection.tables.select do |table|
        Manufacturer.connection.columns(table).any? { |column| column.name == "manufacturer_id" }
      end.to_set

      missing = actual - covered

      return if missing.empty?

      raise "#{missing.to_a.sort.join(", ")} reference manufacturer_id but are not in ASSOCIATED_MODELS"
    end

    private def log(message)
      @logger&.call(message)
    end
  end
end
