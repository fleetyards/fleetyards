# frozen_string_literal: true

require "test_helper"

class Rsi::LoanerLoaderTest < ActiveSupport::TestCase
  test "a row for the Storm and its variant keeps the loaner of both" do
    alpha = create(:model, name: "Mustang Alpha")
    storms = ["Storm", "Storm AA"].map { |name| create(:model, name:) }
    storms.each { |model| ModelLoaner.create!(model:, loaner_model: alpha) }

    ["Storm Variants", "Storm (+ AA)"].each do |name|
      html = "<table><tbody><tr><td>#{name}</td><td>Mustang Alpha</td></tr></tbody></table>"

      assert_equal [[], []], Rsi::LoanerLoader.new.run(html)
      assert_equal storms.to_set, ModelLoaner.where(loaner_model: alpha).map(&:model).to_set
    end
  end

  test "the Centurion row finds the ship under its HM6 name" do
    alpha = create(:model, name: "Mustang Alpha")
    centurion = create(:model, name: "HM6 Centurion")
    html = "<table><tbody><tr><td>Centurion</td><td>Mustang Alpha</td></tr></tbody></table>"

    assert_equal [[], []], Rsi::LoanerLoader.new.run(html)
    assert_equal [centurion], ModelLoaner.where(loaner_model: alpha).map(&:model)
  end
end
