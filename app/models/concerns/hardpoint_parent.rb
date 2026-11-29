# frozen_string_literal: true

# A record whose ports a hardpoint partial renders: a slot, or the part in one.
module HardpointParent
  extend ActiveSupport::Concern

  included do
    attr_accessor :hardpoint_tree
  end

  def hardpoints_in_build
    hardpoint_tree ? hardpoint_tree.children_of(self) : hardpoints.in_build.includes(Hardpoint::RENDERED)
  end
end
