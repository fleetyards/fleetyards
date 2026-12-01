# frozen_string_literal: true

# Files a deposit under the contract a create request names, so goods put
# straight into a contract's destination count towards it.
module ContractDepositFiling
  extend ActiveSupport::Concern

  # True when the request names no contract, or the entry may be filed under
  # the one it names. False leaves the reason on the entry's errors -- call it
  # before saving, which would clear them.
  private def file_under_contract(entry, member_id: nil)
    id = params[:contract_id]
    return true if id.blank?

    link = ::Contracts::DepositLink.new(
      contract: find_filing_contract(id),
      actor: current_resource_owner,
      inventory: entry.inventory,
      member_id:
    )

    unless link.call
      entry.errors.add(:fleet_contract_id, link.error)
      return false
    end

    entry.fleet_contract_id = id
    entry.fleet_contract_contributor_id = link.contributor_id
    true
  end

  # Scoped to the caller's fleets, so an id from a fleet they have nothing to
  # do with reads as no such contract rather than hinting that it exists.
  private def find_filing_contract(id)
    fleet_ids = current_resource_owner.fleet_memberships.kept.accepted.select(:fleet_id)

    ::FleetContract.where(fleet_id: fleet_ids).find_by(id:)
  end
end
