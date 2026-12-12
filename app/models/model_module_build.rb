# frozen_string_literal: true

# What one build of the game says about a model module.
#
# The fifth catalogue, and the last to get one. Two fields is thin next to
# `ModelBuild`'s twenty-eight, and they are not the reason this exists: a module
# row is created by `ModulesImporter` or by an admin, never by the loader, and it
# is shared by every source. Without a row here there is no way to ask whether a
# build describes a module at all -- so a module only the PTU build ships is
# offered under live as well, with an empty loadout, because its slots carry
# `HardpointBuild` rows for ptu and not for live.
class ModelModuleBuild < ApplicationRecord
  include NewestBuild

  belongs_to :model_module

  # Everything a build says, as opposed to what identifies or curates the
  # module. `name`, `slug`, the prices, `manufacturer_id`, `active` and `hidden`
  # are Fleetyards' own and stay on the row.
  #
  # `production_status` stays on the row too, and not because it belongs there:
  # the loader hardcodes it to "flight-ready" while the admin API also permits
  # it, so it is a load-versus-curation conflict that predates this table and
  # wants deciding on its own rather than being quietly settled here.
  FACTS = %i[description cargo_holds medical_beds].freeze

  # The facts `ModelModule` reads through its build. `cargo_holds` is held back
  # for the same kind of reason `ComponentBuild` holds back `manufacturer_id` and
  # `hidden`: a `before_save` reads it. `set_cargo_from_hardpoints` derives
  # `cargo` from `cargo_holds`, so a reader that answered from the build would
  # hand the callback the *previous* build's value on the second load and store a
  # capacity the module does not have. The build row still records it, for a
  # per-build comparison; nothing reads it through.
  #
  # `medical_beds` is read through too, but not by this fallback: for it nil is
  # an answer -- no beds in this build -- not a gap, so `ModelModule` reads the
  # build's value even when it is nil.
  READ_THROUGH = (FACTS - %i[cargo_holds medical_beds]).freeze

  # The same serialization the module declares, so a build reads back the
  # structure the column encodes rather than a raw YAML string.
  serialize :cargo_holds, coder: YAML
  serialize :medical_beds, coder: YAML

  validates :environment, presence: true
  validates :version, presence: true
  validates :model_module_id, uniqueness: {scope: [:environment, :version]}

  # The facts a build row holds, read off a module: the column for those not
  # read through the build, which is what the load just wrote, rather than the
  # stale build row a reload would answer from.
  def self.facts_from(model_module)
    FACTS.index_with do |fact|
      READ_THROUGH.include?(fact) ? model_module.public_send(fact) : model_module.read_attribute(fact)
    end
  end

  # Every build this environment still has.
  scope :for_source, ->(source = ::ScData::Source.current) {
    where(environment: source.environment)
  }

  newest_build_of :model_module

  # The one build the environment is on.
  scope :current, ->(source = ::ScData::Source.current) {
    where(environment: source.environment, version: source.version)
  }

  # The versions worth keeping for one environment, ordered by when they first
  # appeared.
  def self.retained_versions(environment, keep: ::ScData::Source.builds_retained(environment))
    where(environment:)
      .group(:version)
      .minimum(:created_at)
      .sort_by { |_version, first_seen| first_seen }
      .last(keep)
      .map(&:first)
  end
end
