# frozen_string_literal: true

# Components no build describes any more, with the hardpoints they own. Every
# one is a game-file row the export stopped shipping, whose last build was
# pruned before pruning kept each record's newest. The six fuel pods among them
# ship under new keys, and the nozzles carry on as rows of their own.
#
# "Nothing points at" is read off the database at the moment this runs, the way
# the legacy cleanup before it did: every `component_id` and `hardpoint_id`
# column and every polymorphic pair that can name either. The one exception is
# a reference from a hardpoint this deletes as well -- a component's own child
# hardpoints, and a component loaded into one of them. A component's history
# and the notifications about it describe the row rather than use it, so they
# do not keep it.
class DeleteBuildlessComponents < ActiveRecord::Migration[8.1]
  DERIVED_TABLES = %w[component_builds component_build_changes component_hardpoint_transforms].freeze

  DESCRIBING_PAIRS = [
    %w[versions item_type],
    %w[notifications record_type],
    %w[admin_notifications record_type]
  ].freeze

  def up
    components = Component.where.not(id: ComponentBuild.select(:component_id)).pluck(:id).to_set
    hardpoints = Set.new

    # A kept hardpoint keeps the one or the component that owns it, which can
    # free fewer hardpoints in turn, so this narrows until nothing moves.
    loop do
      hardpoints = deletable_hardpoints(components)
      kept = referenced("Component", "component_id", components, except: hardpoints)

      break if kept.empty?

      components -= kept
    end

    Hardpoint.where(id: hardpoints.to_a).delete_all
    say "Deleted #{Component.where(id: components.to_a).delete_all} build-less components and #{hardpoints.size} of their hardpoints"
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  # Every hardpoint under these components, nested ones included, less those
  # something outside that tree points at -- and, through them, their parents.
  private def deletable_hardpoints(components)
    owned = owned_hardpoints(components)

    loop do
      kept = referenced("Hardpoint", "hardpoint_id", owned, except: owned)
      return owned if kept.empty?

      owned -= kept
      owned -= owned_hardpoints(Set.new, under: kept)
    end
  end

  private def owned_hardpoints(components, under: Set.new)
    found = Set.new
    parents = [["Component", components], ["Hardpoint", under]]

    until parents.all? { |_, ids| ids.empty? }
      children = parents.flat_map do |type, ids|
        ids.empty? ? [] : Hardpoint.where(parent_type: type, parent_id: ids.to_a).pluck(:id)
      end.to_set - found

      found.merge(children)
      parents = [["Hardpoint", children]]
    end

    found
  end

  # The ids among `ids` that something references. With `except`, a reference
  # from one of those hardpoints does not count.
  private def referenced(type, id_column_name, ids, except: Set.new)
    return Set.new if ids.empty?

    references(type, id_column_name).each_with_object(Set.new) do |(table, id_column, type_column), found|
      scope = "SELECT refs.#{connection.quote_column_name(id_column)} FROM #{connection.quote_table_name(table)} refs " \
        "WHERE refs.#{connection.quote_column_name(id_column)}::text IN (#{ids.map { |id| connection.quote(id.to_s) }.join(", ")})"
      scope += " AND refs.#{connection.quote_column_name(type_column)} = #{connection.quote(type)}" if type_column
      scope += " AND refs.id::text NOT IN (#{except.map { |id| connection.quote(id.to_s) }.join(", ")})" if table == "hardpoints" && except.any?

      found.merge(connection.select_values(scope).map(&:to_s))
    end
  end

  private def references(type, id_column_name)
    connection.tables.flat_map do |table|
      next [] if DERIVED_TABLES.include?(table)

      columns = connection.columns(table).index_by(&:name)
      direct = columns.key?(id_column_name) ? [[table, id_column_name, nil]] : []
      polymorphic = columns.keys.grep(/_type\z/).filter_map do |type_column|
        next if DESCRIBING_PAIRS.include?([table, type_column])

        id_column = type_column.delete_suffix("_type") + "_id"
        [table, id_column, type_column] if %i[uuid string text].include?(columns[id_column]&.type)
      end

      direct + polymorphic
    end
  end
end
