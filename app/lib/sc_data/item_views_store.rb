# frozen_string_literal: true

module ScData
  # The component and equipment renders sc-tools publishes under `item-views/`.
  class ItemViewsStore < RenderStore
    # "<path>" => {"scKey", "files", "updatedAt"}, where "scKey" is the
    # game-file key of a component or a piece of equipment. The published index
    # names an item by its folder alone, which is that key.
    def items
      index.fetch("items", {}).to_h { |path, entry| [path, {"scKey" => path}.merge(entry)] }
    end

    # Which container look carries which commodities in one build, or nil where
    # none is published for it.
    def cargo_containers(version)
      JSON.parse(client.get_object(bucket:, key: key_for("cargo_containers/#{version}.json")).body.read)
    rescue Aws::S3::Errors::NoSuchKey
      nil
    end

    private def prefix
      "item-views"
    end
  end
end
