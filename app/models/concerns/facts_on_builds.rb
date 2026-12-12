# frozen_string_literal: true

# For a catalogue whose game facts live only on its build table. The row keeps
# what identifies the record and what a person curates; every fact is read off
# the build we are on, or the last one that described the record.
module FactsOnBuilds
  extend ActiveSupport::Concern

  class_methods do
    attr_reader :facts_build_class

    def facts_on_builds(build_class)
      @facts_build_class = build_class

      # The columns stay until the next release drops them, so the release still
      # running during a deploy can read them.
      self.ignored_columns += build_class::FACTS.map(&:to_s)

      # Only for a record no build of this environment has described -- one only
      # the PTU has shipped, read on a live page through an inventory entry.
      has_one :newest_build_anywhere, -> { order(created_at: :desc, id: :desc) },
        class_name: build_class.name, inverse_of: name.underscore.to_sym

      build_class::FACTS.each do |fact|
        define_method(fact) { facts&.public_send(fact) }
      end
    end
  end

  def facts
    build || last_build || newest_build_anywhere
  end

  # An admin correction is a correction to the build we are on: the facts go
  # there, and the rest of the attributes to the row.
  #
  # The next load overwrites it, and that is the point: the game files hold what
  # is actually in the game, so a wrong value here is a parser bug, and the fix
  # belongs in the parser.
  #
  # A retired record has no build we are on, and the last one it had is
  # rewritten by nothing, so a fact edit there is refused rather than landing
  # nowhere. The edit form sends every fact with every save, so only a fact that
  # would actually change counts: an image upload on a retired record still
  # goes through.
  def update_with_facts(attributes)
    attributes = attributes.to_h.symbolize_keys
    fact_names = self.class.facts_build_class::FACTS
    facts_attributes = attributes.slice(*fact_names)

    current = reload_build if facts_attributes.present?

    if current.nil? && changes_facts?(facts_attributes)
      errors.add(:base, :not_in_current_build)
      return false
    end

    transaction do
      current&.assign_attributes(facts_attributes)
      assign_attributes(attributes.except(*fact_names))

      # The row is saved after the build has its new values, because its slug
      # is made from the name the build now says.
      unless current.nil? || current.valid?
        current.errors.each { |error| errors.add(error.attribute, error.type, **error.options) }
        return false
      end

      raise ActiveRecord::Rollback unless save

      current&.save!

      true
    end || false
  end

  private def changes_facts?(facts_attributes)
    return false if facts_attributes.empty?

    # Cast the way the build would store them, so "2" and 2 or "torso" and 3
    # compare as the same value.
    proposed = self.class.facts_build_class.new(facts_attributes)

    facts_attributes.keys.any? { |fact| proposed.public_send(fact) != facts&.public_send(fact) }
  end
end
