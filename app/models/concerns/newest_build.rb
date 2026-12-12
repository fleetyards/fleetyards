# frozen_string_literal: true

# The `newest` scope of a catalogue's build table: of every build an
# environment still retains, only the newest per record.
#
# A correlated subquery rather than an ORDER BY, so preloading `last_build` for
# a page of rows fetches one build each instead of every retained one -- and
# runs nested preloads hung off `last_build` for that one build only.
module NewestBuild
  extend ActiveSupport::Concern

  class_methods do
    # `record` is the build's `belongs_to` to the catalogue row it describes.
    def newest_build_of(record)
      foreign_key = connection.quote_column_name(reflect_on_association(record).foreign_key)
      table = quoted_table_name

      scope :newest, ->(source = ::ScData::Source.current) {
        for_source(source).where(<<~SQL.squish)
          #{table}.id = (
            SELECT newest.id FROM #{table} newest
            WHERE newest.#{foreign_key} = #{table}.#{foreign_key}
              AND newest.environment = #{table}.environment
            ORDER BY newest.created_at DESC, newest.id DESC
            LIMIT 1
          )
        SQL
      }
    end
  end
end
