# frozen_string_literal: true

# One thing a mission pays, as one build of the game states it.
#
# A mission can carry a lot of these -- the busiest awards reputation with three
# orgs and a weighted set of eleven items -- because the export declares one
# result per outcome and per recipient.
class GameMissionReward < ApplicationRecord
  belongs_to :build, class_name: "GameMissionBuild", inverse_of: :rewards,
    foreign_key: :game_mission_build_id

  # The component, equipment or commodity an item award names, where the
  # catalogue carries one.
  belongs_to :catalogue_item, polymorphic: true, optional: true

  # A ship award that is a fitting of a ship the catalogue has, and is kept as
  # that ship's loadout.
  belongs_to :system_loadout, -> { offered.joins(:model).merge(::Model.visible.active) },
    class_name: "VehicleLoadout", foreign_key: :entity_class, primary_key: :sc_ref,
    optional: true, inverse_of: false

  CATALOGUE_ITEM_TYPES = %w[Component Equipment Commodity].freeze

  # Reputation and items are most of it; a badge is a cosmetic the game tracks;
  # currency is the eight contracts that state a figure.
  #
  # `ContractResult_CalculatedReward` is deliberately not a kind. It is what the
  # other 2352 award and it states nothing at all -- carrying it would put a
  # reward on a page that could say only "there is one".
  KINDS = %w[reputation item badge currency].freeze

  # Reputation only. The export names the first of its five result flags
  # nowhere, but it sits on nearly every gain, so it reads as completion; the
  # others are only said not to be it. Null where the award sets no flag.
  OUTCOMES = %w[completed not_completed].freeze

  validates :kind, presence: true, inclusion: {in: KINDS}
  validates :outcome, inclusion: {in: OUTCOMES}, allow_nil: true

  scope :of_kind, ->(kind) { where(kind:) }

  # The game works the figure out when it generates the mission, so the export
  # states that the contract pays and not how much. 2352 of the 2536 are in
  # this position against 8 that state an amount -- which is why the amount
  # being absent has to be said rather than left as a blank.
  #
  # Unambiguous without a column of its own: every one of the 8 carries an
  # amount, including the contract whose amount is zero.
  def calculated?
    kind == "currency" && amount.nil?
  end

  # A reputation loss is a reward the same way a gain is: 16 of the 58 amounts
  # the export declares are negative, and a contract that costs you standing
  # with the other side is stating a real consequence.
  def penalty?
    kind == "reputation" && amount.to_i.negative?
  end
end
