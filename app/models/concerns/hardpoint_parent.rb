# frozen_string_literal: true

# A record whose ports a hardpoint partial renders: a slot, or the part in one.
module HardpointParent
  extend ActiveSupport::Concern

  included do
    attr_accessor :hardpoint_tree
  end

  # Without a tree from the caller, one for these rows, so the levels below
  # them still load a level at a time.
  def hardpoints_in_build
    return hardpoint_tree.children_of(self) if hardpoint_tree

    HardpointTree.attach(hardpoints.in_build.includes(Hardpoint::RENDERED).to_a)
  end
end
