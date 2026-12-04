# frozen_string_literal: true

json.uec_balance(@wallet_visible ? @game_state.uec_balance : nil)
json.uec_balance_at(@wallet_visible ? @game_state.uec_balance_at : nil)

contract = @game_state.contract if @contract_visible
if contract.present?
  json.contract do
    json.contract_id contract["contract_id"]
    json.title contract["title"]
    json.giver_name contract["giver_name"]
    json.current_objective contract["current_objective"]
    json.objectives_completed contract["objectives_completed"]
    json.objectives_total contract["objectives_total"]
    json.ends_at contract["ends_at"]
  end
else
  json.contract nil
end
json.contract_at(@contract_visible ? @game_state.contract_at : nil)
