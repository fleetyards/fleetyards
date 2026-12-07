module ScData
  module Parser
    # The game's register of resources: every commodity hauled by volume, and
    # the groups they are filed under. Crates and mineable ores both point into
    # it rather than naming their commodity directly.
    module ResourceDatabase
      RESOURCE_TYPES_PATH = "resourcetypedatabase/resourcetypedatabase.records.xml"

      # The record type is what separates a good from the name of a category of
      # them: the groups carry their label under the same "items_commodities_type_*"
      # keys the crates use for theirs.
      RESOURCE_TYPE = "ResourceType"
      RESOURCE_TYPE_GROUP = "ResourceTypeGroup"

      private def resource_database
        @resource_database ||= begin
          root = Hash.from_xml(File.read("#{import_path}/#{RESOURCE_TYPES_PATH}")).values.first

          root.is_a?(Hash) ? root.each_value.flat_map { |values| Array.wrap(values) }.select { |values| values.is_a?(Hash) } : []
        rescue Errno::ENOENT
          []
        end
      end
    end
  end
end
