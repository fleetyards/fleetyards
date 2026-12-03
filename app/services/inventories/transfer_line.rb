# frozen_string_literal: true

module Inventories
  # One position, how much of it is moving, and which quality grades that comes
  # out of.
  #
  # A position holds entries at several grades -- mined ore comes that way -- so
  # "5 of 105 SCU" has to say *which* 5. Taking the amount and leaving the grade
  # unset, which is what this did first, writes a withdrawal into a quality
  # group no deposit occupies. `current_stock` groups by quality and hides any
  # group that is not positive, so those withdrawals became invisible: the list
  # kept showing the original 105 while the position's real net fell to 60, and
  # the same 5 SCU could be sent again and again against a number that never
  # moved.
  #
  # So a line is spent across the grades that are actually there, one withdrawal
  # per grade, and the deposits mirror them -- which keeps the grades rather
  # than losing them.
  #
  # A crafted part is a lot of its own in the same way, and travels with the
  # recipe and grades it was made from.
  class TransferLine
    # A crafted lot names its own part: the position's reference entry may be
    # another lot's, or one typed by hand.
    Lot = Struct.new(:quality, :crafted_blueprint_id, :crafted_qualities, :item_type, :item_id) do
      def crafted?
        crafted_blueprint_id.present?
      end
    end

    # The lot a request line names, when it names one, by the same three things
    # `current_stock` groups by. A line picked from a stock row means that row:
    # spending it across the position's grades instead shipped the lowest grade
    # first, so moving 0.6 SCU of 786-grade ore took the cheapest ore on hand
    # and left most of the 786 behind.
    #
    # Naming none of the three keeps a line spread across every grade, for a
    # caller that only knows positions.
    RequestedLot = Struct.new(:quality, :crafted_blueprint_id, :crafted_qualities) do
      def self.from(attributes)
        return unless %i[quality crafted_blueprint_id crafted_qualities].any? { |key| attributes.key?(key) }

        quality = attributes[:quality]

        new(quality.blank? ? nil : quality.to_i, attributes[:crafted_blueprint_id].presence,
          attributes[:crafted_qualities])
      end

      # Request keys arrive decamelized, while a stored lot keeps whatever its
      # slot names were written with, so both sides are compared the same way.
      def self.normalize_qualities(qualities)
        (qualities.presence || {}).to_h.to_h do |slot, grade|
          [slot.to_s.split(/(?=[A-Z])/).join("_").downcase, grade.to_i]
        end
      end

      def matches?(lot)
        lot.quality == quality &&
          lot.crafted_blueprint_id.presence == crafted_blueprint_id &&
          self.class.normalize_qualities(lot.crafted_qualities) == self.class.normalize_qualities(crafted_qualities)
      end

      def key
        [quality, crafted_blueprint_id, self.class.normalize_qualities(crafted_qualities)]
      end
    end

    Allocation = Struct.new(:lot, :quantity) do
      delegate :quality, to: :lot
    end

    attr_reader :position, :stock_item, :quantity, :grades

    # `grades` is [[lot, available], ...], where a lot may also be a bare
    # quality. Lowest first, and nil -- stock nobody graded -- ahead of
    # everything, and crafted parts after all of it: a transfer ships what is
    # least valuable unless it is shipping the lot.
    #
    # A `requested` lot narrows the grades to that one lot.
    def initialize(position:, stock_item:, quantity:, grades: [], requested: nil)
      @position = position
      @stock_item = stock_item
      @quantity = quantity
      @grades = grades
        .map { |lot, amount| [lot.is_a?(Lot) ? lot : Lot.new(lot), amount] }
        .select { |lot, _| requested.nil? || requested.matches?(lot) }
        .sort_by { |lot, _| [lot.crafted? ? 1 : 0, lot.quality.nil? ? 0 : 1, lot.quality.to_i] }
    end

    def available
      grades.sum { |_, amount| amount.to_d }
    end

    # `each_with_object` rather than `filter_map`, because a `break` inside
    # `filter_map` returns nil for the whole call rather than the entries
    # gathered so far.
    def allocations
      remaining = quantity.to_d

      grades.each_with_object([]) do |(lot, amount), taken|
        next if remaining <= 0

        amount = [remaining, amount.to_d].min
        next if amount <= 0

        remaining -= amount

        taken << Allocation.new(lot, amount)
      end
    end

    def attributes_for(allocation)
      {
        name: position.name,
        category: position.category,
        unit: position.unit,
        quantity: allocation.quantity,
        quality: allocation.quality,
        item_type: allocation.lot.crafted? ? allocation.lot.item_type : reference&.item_type,
        item_id: allocation.lot.crafted? ? allocation.lot.item_id : reference&.item_id,
        crafted_blueprint_id: allocation.lot.crafted_blueprint_id,
        crafted_qualities: allocation.lot.crafted_qualities
      }
    end

    # The entry the position borrows its catalogue link -- and therefore its
    # image -- from, so a commodity donated to a fleet arrives looking like that
    # commodity rather than as a bare hand-typed name.
    private def reference
      stock_item.reference_entry
    end
  end
end
