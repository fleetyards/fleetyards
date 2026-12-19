# frozen_string_literal: true

module BuybackPledges
  # Replaces a user's buy-back list with the one read from RSI. The RSI page is
  # the whole truth: a pledge that was bought back simply stops being listed, so
  # anything not in `items` goes.
  class Sync
    # The list replaces everything stored, so an entry that cannot be stored
    # would delete its own row while the sync reports success. One such entry
    # refuses the whole list instead.
    class InvalidSnapshot < StandardError; end

    ATTRIBUTES = %i[
      kind name upgraded reclaimed_on contained image_url
      upgrade_from_ship_id upgrade_to_ship_id upgrade_to_sku_id
    ].freeze

    attr_reader :user, :items

    # The names behind the counts, for the run's import to list. Set by `run`.
    attr_reader :added_names, :removed_names

    def initialize(user, items)
      @user = user
      @items = items.map { |item| item.to_h.deep_transform_keys { |key| key.to_s.underscore.to_sym } }
    end

    def run
      rows = build_rows
      pledge_ids = rows.pluck(:rsi_pledge_id)

      # The user row as a mutex: two overlapping syncs would each delete against
      # their own list before either inserted, and leave the union of both.
      user.with_lock do
        existing_ids = user.buyback_pledges.pluck(:rsi_pledge_id)
        leaving = user.buyback_pledges.where.not(rsi_pledge_id: pledge_ids)
        @removed_names = leaving.pluck(:name).sort
        removed = leaving.delete_all
        stored = existing_ids.to_set
        @added_names = rows.reject { |row| stored.include?(row[:rsi_pledge_id]) }.pluck(:name).sort

        # One `upsert_all` per set of columns, since it writes every column it
        # is given: rows without availability must leave the stored one alone.
        rows.group_by(&:keys).each_value do |group|
          BuybackPledge.upsert_all(group, unique_by: %i[user_id rsi_pledge_id])
        end

        {
          total: rows.size,
          added: (pledge_ids - existing_ids).size,
          removed:,
          detailsPending: details_pending.pluck(:rsi_pledge_id)
        }
      end
    end

    # A buy-back costs what the pledge was bought for, so its details are read
    # once. An upgrade is priced from our own ship prices and has no buy-back
    # page, so it is never read. A pack of several ships, or an upgraded pledge,
    # read before its ships were stored is read once more for them: only its
    # page names the ships it holds as bought.
    private def details_pending
      pledges = user.buyback_pledges.where.not(kind: "upgrade")
      unread_ships = pledges.where(ship_names: nil)

      pledges.where(details_synced_at: nil)
        .or(unread_ships.where(Arel.sql(BuybackPledge::MULTI_SHIP_SQL)))
        .or(unread_ships.where(upgraded: true))
    end

    # One row per pledge id: a duplicate inside one `upsert_all` is an error in
    # Postgres ("ON CONFLICT DO UPDATE command cannot affect row a second time").
    private def build_rows
      items.each do |item|
        next if item[:id].present? && item[:name].present? && BuybackPledge::KINDS.include?(item[:kind])

        raise InvalidSnapshot
      end

      items.map { |item| row(item) }.uniq { |row| row[:rsi_pledge_id] }
    end

    # A list read before availability was has none, which says nothing about
    # it: a new pledge takes the column's default, a stored one keeps its own.
    private def row(item)
      row = ATTRIBUTES.index_with { |attribute| item[attribute] }.merge(
        user_id: user.id,
        rsi_pledge_id: item[:id].to_s,
        upgraded: ActiveModel::Type::Boolean.new.cast(item[:upgraded]) || false,
        image_url: item[:image],
        rsi_page: item[:page].presence&.to_i
      )

      %i[upgrade_from_ship_id upgrade_to_ship_id].each do |attribute|
        row[attribute] = retired_ship_ids.fetch(row[attribute].to_i, row[attribute])
      end

      available = ActiveModel::Type::Boolean.new.cast(item[:available])
      available.nil? ? row : row.merge(available:)
    end

    private def retired_ship_ids
      @retired_ship_ids ||= ModularHull.retired.to_h { |model, hull| [model.rsi_id, hull.model.rsi_id] }.compact
    end
  end
end
