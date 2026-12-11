# frozen_string_literal: true

module ScData
  # Attaches the renders sc-tools publishes to the item-views bucket to the
  # component, piece of equipment, cargo container or cargo frame whose key the item is
  # listed under. Filenames follow the ship renders' rules; a name for a field an item
  # does not have -- a coloured, extended or landed view -- is skipped.
  #
  # Renders go live without review, so every run logs what it attached.
  #
  # Given a record, only that item is synced, and its listing is compared render
  # by render even when the digest says nothing changed, so a render detached in
  # the admin comes back. A view uploaded by hand over an imported render is
  # kept: the stored md5s still name the render it replaced.
  #
  # Forced, every item's listing is compared render by render, so a render
  # missing from a record whose digest is current comes down again. One
  # detached in the admin stays detached: only syncing the item restores it.
  class ItemViewsImportJob < ApplicationJob
    include RenderImport
    include TracksRun

    sidekiq_options queue: "loaders"

    ITEM_CLASSES = %w[Component Equipment].freeze
    FIELDS = (ItemViews::ATTACHMENT_NAMES.map(&:to_s) + %w[attach_points]).to_set.freeze
    # A module's hull and its export, which only a component has.
    HULL_FIELDS = %w[holo_hull hardpoint_transforms holo_doors].to_set.freeze
    ATTACH_POINTS_NAME = "attach_points.json"

    # One item is not a run of its own worth a record.
    def perform(record_type = nil, record_id = nil, force = false, admin_user_id = nil)
      return unless ::ScData::ItemViewsStore.configured?
      return sync(record_type, record_id, force) if record_id

      track_run(::Imports::ScData::ItemViewsImport, admin_user_id:) { sync(nil, nil, force) }
    end

    private def sync(record_type, record_id, force)
      @restore_detached = record_id.present?
      store = ::ScData::ItemViewsStore.new
      unless record_id
        import_cargo_containers(store)
        ::CargoFrame.ensure_all
      end
      items = store.items

      if record_id
        target = record_type.constantize.find_by(id: record_id) if ITEM_CLASSES.include?(record_type)
        items = target&.sc_key ? items.select { |_path, entry| entry["scKey"] == target.sc_key } : {}
        log(:info, "no renders listed for #{record_type} #{record_id}") if items.empty?
      end

      records = records_for(items)
      paths_by_key = items.keys.group_by { |path| items[path]["scKey"] }
      attached = {}
      unknown = []

      @progress&.step("item_views", total: items.size)

      items.each do |path, entry|
        record = records[path]

        if record.nil?
          unknown << (entry["scKey"] || path)
          next
        end

        next if target && record != target

        # Two folders claiming one item would replace each other's renders on
        # every run.
        if paths_by_key[entry["scKey"]].size > 1
          log(:warn, "#{entry["scKey"]} is listed under #{paths_by_key[entry["scKey"]].join(", ")}, skipped")
          next
        end

        next if record_id.nil? && !force && record.item_views_digest == entry["files"]

        @hull = record.is_a?(Component)
        fields = import(store, record, path, entry["files"])
        attached[record.sc_key] = fields if fields.any?
      rescue => e
        # Left on the old digest, so the next run tries the item again.
        log(:error, "#{path} failed: #{e.class}: #{e.message}")
        Appsignal.report_error(e)
      ensure
        @progress&.advance
      end

      log(:info, "no item for #{unknown.size} keys: #{unknown.join(", ")}") if unknown.any?
      attached.each { |sc_key, fields| log(:info, "attached #{sc_key}: #{fields.join(", ")}") }
      log(:info, "attached #{attached.values.sum(&:size)} renders to #{attached.size} items")

      {attached:, unknown:}
    end

    # Renders that have no record to go on yet are still worth the rest.
    private def import_cargo_containers(store)
      ::ScData::CargoContainersImport.new(store, logger: method(:log)).call
    rescue => e
      log(:error, "cargo containers failed: #{e.class}: #{e.message}")
      Appsignal.report_error(e)
    end

    # The record of every listed item. The loaders file a game-file key as
    # either a component or equipment, but each table is only unique on its
    # own, and a key two of them carry names neither.
    private def records_for(items)
      keys = items.values.pluck("scKey").compact

      by_sc_key = [Component, Equipment, CargoContainer, CargoFrame]
        .flat_map { |klass| klass.where(sc_key: keys).to_a }
        .group_by(&:sc_key)
        .filter_map do |sc_key, records|
          next [sc_key, records.first] if records.one?

          log(:warn, "#{sc_key} is both a #{records.map { |record| record.class.name.underscore.humanize.downcase }.join(" and a ")}, skipped")
          nil
        end
        .to_h

      items.to_h { |path, entry| [path, by_sc_key[entry["scKey"]]] }
    end

    RIGGED_NAME = /\Arigged_(\w+)\.glb\z/

    private def field_for(name)
      return "attach_points" if name == ATTACH_POINTS_NAME

      hull_field = HullExport.field_for(name.split("/").last.to_s) || ShipViewFields.field_for(name)
      return (hull_field if @hull) if HULL_FIELDS.include?(hull_field)

      if (rigged = RIGGED_NAME.match(name))
        field = "holo_rigged_#{rigged[1]}"

        return field if FIELDS.include?(field)
      end

      field = ShipViewFields.field_for(name)

      field if FIELDS.include?(field)
    end

    # A full run can re-read a listing whose digest it already holds, so it
    # leaves a render detached in the admin alone; syncing the item restores it.
    private def restore_detached? = @restore_detached

    # The helpers an item is hung by -- where a weapon meets its back mount or
    # holster, a backpack its core -- in its holo's frame:
    # {"helpers" => {"<name>" => {"position" => [x, y, z], "rotation" => [x, y, z, w]}}}.
    private def render_data(field, file)
      return HullExport.read(field, file) if HULL_FIELDS.include?(field)

      data = JSON.parse(file.read)
      helpers = data["helpers"] if data.is_a?(Hash)

      raise ArgumentError, "no helpers listed" unless helpers.is_a?(Hash)

      helpers.each do |name, helper|
        raise ArgumentError, "helper #{name} is malformed" unless valid_helper?(helper)
      end

      helpers
    end

    private def valid_helper?(helper)
      helper.is_a?(Hash) &&
        numbers?(helper["position"], 3) &&
        numbers?(helper["rotation"], 4)
    end

    private def numbers?(values, count)
      values.is_a?(Array) && values.size == count && values.all?(Numeric)
    end

    private def render_metadata(_record, _field) = {}

    private def render_md5s_column = :item_view_md5s

    private def render_digest_column = :item_views_digest
  end
end
