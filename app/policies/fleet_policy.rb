class FleetPolicy < FleetBasePolicy
  default_rule :manage?

  def create?
    true
  end

  def invites?
    true
  end

  def my?
    true
  end

  def show?
    accepted_fleet_membership.present?
  end

  def show_for_membership?
    fleet_membership.present?
  end

  def manage_calendar?
    accepted_fleet_membership&.has_access?(["fleet:manage", "fleet:events:manage"])
  end

  def manage?
    accepted_fleet_membership&.has_access?(["fleet:manage"])
  end

  def manage_features?
    manage?
  end

  def manage_rsi_verification?
    manage?
  end

  def manage_fid_claim?
    manage?
  end

  def update?
    accepted_fleet_membership&.has_access?(["fleet:manage", "fleet:update", "fleet:update:description", "fleet:update:images"])
  end

  def destroy?
    accepted_fleet_membership&.has_access?(["fleet:manage", "fleet:delete"])
  end

  relation_scope do |relation|
    relation.kept.where(id: user.fleet_ids)
  end

  params_filter(:create) do |params|
    params.permit(%i[fid name rsi_sid])
  end

  params_filter do |params|
    allowed_params = []

    if accepted_fleet_membership&.has_access?(["fleet:manage", "fleet:update"])
      allowed_params << [
        :fid, :name, :description, :logo, :background_image, :public_fleet, :public_fleet_stats, :public_awards,
        :allies_fleet, :allies_fleet_stats, :allies_fleet_members, :squadrons_enabled, :personal_contracts_enabled,
        :remove_logo, :remove_background, :homepage, :rsi_sid, :discord, :ts, :youtube,
        :twitch, :alignment, :headquarters, :headquarters_location_id,
        :transport_contract_cover, :procurement_contract_cover, :crafting_contract_cover,
        :mission_contract_cover
      ]
    end

    # Whether strangers find the fleet is the managers' call alone, like who
    # may manage it.
    if accepted_fleet_membership&.has_access?(["fleet:manage"])
      allowed_params << [:listed]
    end

    if accepted_fleet_membership&.has_access?(["fleet:update:description"])
      allowed_params << [:description]
    end

    if accepted_fleet_membership&.has_access?(["fleet:update:images"])
      # The contract covers are images, so the image privilege reaches them too.
      allowed_params << [
        :logo, :background_image, :remove_logo, :remove_background,
        :transport_contract_cover, :procurement_contract_cover, :crafting_contract_cover,
        :mission_contract_cover
      ]
    end

    params.permit(*allowed_params.flatten)
  end
end
