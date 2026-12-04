# You can setup your Rails state here
require "factory_bot_rails"

Rails.logger.info "E2E: Creating fleet_task_forces scenario test data..."

officer = FactoryBot.create(:user, username: "fieldofficer", password: "password")

fleet = FactoryBot.create(:fleet, name: "Merc Guild", fid: "MERCGUILD", officers: [officer])

nyx = FactoryBot.create(:location, name: "Nyx", kind: "system")
FactoryBot.create(:location, name: "Levski", kind: "station", parent: nyx, system: nyx)

Flipper.add(:fleet_task_forces) unless Flipper.exist?(:fleet_task_forces)
Flipper.enable_actor(:fleet_task_forces, fleet)

Rails.logger.info "E2E: Created fleet_task_forces scenario test data"
