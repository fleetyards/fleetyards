# frozen_string_literal: true

module Inventories
  # Turns a request -- some positions, some quantities, and a target -- into a
  # transfer, and carries it out as far as it is allowed to go.
  #
  # All-or-nothing. If one line names a position that is not there, or asks for
  # more than the position holds, the whole set is refused rather than a partial
  # shipment leaving. A partial unload is not something the interface could
  # offer to undo.
  class TransferBuilder
    include ActiveModel::Model

    # `quantity` is an attribute this reports errors on, and `ActiveModel::Error`
    # reads it to build the message. Without it every over-quantity refusal
    # raised `NoMethodError` inside `ValidationError`, so a request that should
    # have been a clean 400 came back a 500 -- and the reason the caller needed
    # never reached them.
    attr_reader :transfer, :refusal, :quantity

    # Whose share of a fleet inventory a shipment leaves from when the request
    # does not say -- see `source_holder_id`.
    UNNAMED = Object.new.freeze

    def initialize(source:, actor:, lines:, destination: nil, recipient: nil, note: nil, contract: nil,
      source_holder_id: UNNAMED)
      @source = source
      @source_holder_id = source_holder_id.equal?(UNNAMED) ? UNNAMED : source_holder_id.presence
      @actor = actor
      @requested_lines = Array(lines)
      @destination = destination
      @recipient = recipient
      @note = note
      @contract = contract
      @authorizer = TransferAuthorizer.new(actor)

      address_contract_delivery_to_author if contract_hangar_delivery?
    end

    def call
      return false unless authorized_to_send?
      return false unless lines_resolve?
      return false unless target_resolves?
      return false unless contract_link_allowed?

      ::ActiveRecord::Base.transaction do
        # The recipient row is taken before the gate counts what is waiting for
        # them. The cap is a check-then-insert, so without this two sends near
        # the limit both read the same count and both write a row -- which is
        # precisely the burst the cap exists to stop. Locking the party makes
        # the second wait and re-read what the first left.
        #
        # Before the inventory lock `withdrawal_does_not_exceed_stock` takes,
        # keeping one lock order across every path.
        @recipient.lock! if @recipient.present?

        unless permitted_by_gate?
          raise ::ActiveRecord::Rollback
        end

        @transfer = build_transfer

        unless @transfer.save
          errors.merge!(@transfer.errors)
          raise ::ActiveRecord::Rollback
        end

        TransferExecutor.new(@transfer, actor: @actor).dispatch(lines, **holder_filter)

        complete_immediately if immediate?
      end

      errors.empty? && @transfer&.persisted?
    rescue TransferExecutor::Rejected => e
      errors.merge!(e.record.errors)
      false
    end

    # A transfer whose initiator could have made the deposit themselves: there
    # is nobody to ask, so it is carried out on the spot.
    def immediate?
      @destination.present? && @authorizer.may_deposit_into?(@destination)
    end

    def lines
      @lines ||= @requested_lines.filter_map { |line| resolve_line(line) }
    end

    # A contractor naming the author's own inventory as a contract's destination
    # cannot put the goods away themselves, so the shipment is addressed to the
    # author instead -- with the inventory left off it. A pending transfer never
    # names a destination, which is what keeps the contractor from reading the
    # inventory it is headed for; the author chooses it on acceptance.
    private def contract_hangar_delivery?
      @contract.present? && @destination.is_a?(::Inventory) &&
        @destination == @contract.destination_inventory &&
        !@authorizer.may_deposit_into?(@destination)
    end

    private def address_contract_delivery_to_author
      @recipient = @contract.created_by
      @destination = nil
      @solicited = true
    end

    private def build_transfer
      transfer = ::InventoryTransfer.new(initiated_by: @actor, note: @note, fleet_contract: @contract)
      transfer.source = @source

      # Whose goods these are, written down while the source still exists --
      # deleting it later nulls the only other record of it. Never the actor: an
      # officer dispatching on a member's behalf is not the contributor.
      if @contract.present?
        party = ::InventoryTransfer.party_of(@source)
        transfer.fleet_contract_contributor_id = party.id if party.is_a?(::User)
      end

      if immediate?
        transfer.destination = @destination
      else
        transfer.recipient_party = @recipient
        transfer.expires_at = Time.current + ::InventoryTransfer::DEFAULT_TTL
      end

      transfer
    end

    private def complete_immediately
      TransferExecutor.new(@transfer, actor: @actor).deliver
      @transfer.resolved_by = @actor
      @transfer.accept!
    end

    # A refused link is an error rather than a transfer quietly filed under
    # nothing: a contractor who named a contract and got an ordinary transfer
    # back would have no way to tell until the progress bar failed to move.
    private def contract_link_allowed?
      return true if @contract.blank?

      link = ::Contracts::TransferLink.new(
        contract: @contract, actor: @actor,
        source: @source, destination: @destination, recipient: @recipient
      )

      return true if link.call

      errors.add(:base, link.error)
      false
    end

    private def authorized_to_send?
      return true if @authorizer.may_withdraw_from?(@source)

      errors.add(:base, :forbidden)
      false
    end

    private def lines_resolve?
      if @requested_lines.empty?
        errors.add(:lines, :blank)
        return false
      end

      if lines.size != @requested_lines.size
        errors.add(:lines, :invalid)
        return false
      end

      lines.all? { |line| quantity_available?(line) }
    end

    private def quantity_available?(line)
      if line.quantity <= 0
        errors.add(:quantity, :greater_than, count: 0)
        return false
      end

      # Checked against the grades the line can actually be spent across, which
      # is the same number `stock_positions` reports.
      return true if line.quantity <= line.available

      errors.add(:quantity, :insufficient_stock,
        message: "exceeds current stock of #{line.position.name} (#{line.available.to_f})")
      false
    end

    # Exactly one of the two, and a destination the sender may not deposit into
    # is not a destination -- it is a recipient they have to ask.
    private def target_resolves?
      if @destination.present?
        return true if immediate?

        # Naming an inventory you cannot write to would leak whether it exists.
        # The party that holds it is what a sender may address instead.
        errors.add(:base, :forbidden)
        return false
      end

      if @recipient.blank?
        errors.add(:base, :no_target)
        return false
      end

      if @recipient == sender_party
        errors.add(:base, :destination_is_source)
        return false
      end

      true
    end

    private def permitted_by_gate?
      return true if immediate?

      @refusal = TransferGate.new(sender: sender_party, recipient: @recipient, actor: @actor,
        solicited: @solicited || false).refusal

      return true if @refusal.nil?

      # The code, with the message beside it -- not the message as the code.
      # `errors.add(:base, "some sentence")` makes that sentence the error type,
      # so the serialised `code` came out as the human text and a client had
      # nothing stable to branch on.
      errors.add(:base, @refusal.code, message: @refusal.message)
      false
    end

    private def sender_party
      @sender_party ||= case @source
      when ::FleetInventory then @source.fleet
      else @source.holder
      end
    end

    # What the position holds, per lot: a quality grade, or a crafted part with
    # the grades it was made from. `current_stock` is the same rollup the list
    # renders, so a line can only be spent on lots the reader can see.
    private def grades_for(position)
      @grades ||= @source.current_stock(**holder_filter).group_by { |row| row.position_id }

      (@grades[position.id] || []).map { |row| [lot_of(row), row.net_quantity] }
    end

    private def lot_of(row)
      TransferLine::Lot.new(row.quality, row.crafted_blueprint_id, row.crafted_qualities, row.item_type, row.item_id)
    end

    # A fleet's stock is split between the members carrying it, and a shipment
    # leaves from one of them.
    private def holder_filter
      @source.is_a?(::FleetInventory) ? {holder_id: source_holder_id} : {}
    end

    # Named, or null for the unassigned share. Left out, the actor's own share
    # when it covers every line, else the unassigned share -- so a client that
    # knows nothing of holders can still ship what it deposited itself.
    private def source_holder_id
      return @source_holder_id unless @source_holder_id.equal?(UNNAMED)

      @resolved_source_holder_id ||= [actor_covers_lines? ? @actor.id : nil]
      @resolved_source_holder_id.first
    end

    # Summed per lot and per position, since a request may name either more than
    # once -- and a line naming no lot draws on the very grades another line
    # names, so the lots fitting one by one does not make the position fit.
    # Keyed by the stored id rather than the one the request spelled.
    private def actor_covers_lines?
      held = @source.current_stock(holder_id: @actor.id).group_by(&:position_id)

      requested = {}
      per_lot = Hash.new(0)
      per_position = Hash.new(0)

      @requested_lines.each do |line|
        attributes = line_attributes(line)
        position = @source.positions.find_by(id: attributes[:position_id])
        return false if position.blank?

        lot = TransferLine::RequestedLot.from(attributes)
        key = [position.id, lot&.key]
        quantity = attributes[:quantity].to_d

        requested[key] = lot
        per_lot[key] += quantity
        per_position[position.id] += quantity
      end

      held_in = ->(position_id, lot = nil) do
        rows = held.fetch(position_id, [])
        rows = rows.select { |row| lot.matches?(lot_of(row)) } if lot
        rows.sum { |row| row.net_quantity.to_d }
      end

      per_position.all? { |position_id, quantity| quantity <= held_in.call(position_id) } &&
        per_lot.all? { |key, quantity| quantity <= held_in.call(key.first, requested[key]) }
    end

    private def line_attributes(line)
      (line.respond_to?(:to_unsafe_h) ? line.to_unsafe_h : line).to_h.symbolize_keys
    end

    private def resolve_line(line)
      attributes = line_attributes(line)

      position = @source.positions.find_by(id: attributes[:position_id])
      return if position.blank?

      stock_item = @source.stock_item(position.slug)
      return if stock_item.blank?

      TransferLine.new(position:, stock_item:, quantity: attributes[:quantity].to_d,
        grades: grades_for(position), requested: TransferLine::RequestedLot.from(attributes))
    end
  end
end
