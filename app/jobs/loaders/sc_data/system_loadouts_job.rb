# frozen_string_literal: true

module Loaders
  module ScData
    # The system loadouts alone, for when an admin says what an unlisted ship is:
    # the next full load only comes with the next build.
    class SystemLoadoutsJob < ::Loaders::BaseJob
      include FetchesParsedTree
      include OneLoadAtATime

      def perform
        one_load_at_a_time do
          fetch_parsed_tree!

          ::ScData::CodeDigest.partial_load!

          ::ScData::Loader::SystemLoadoutsLoader.new.all
        end
      end
    end
  end
end
