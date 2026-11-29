# frozen_string_literal: true

# The ports a rendered hardpoint list nests: each slot's own, and those of the
# part sitting in it. Asking one record of a level for its children loads them
# for every record of that level, so a list costs a query per level rather
# than one per slot -- and a response served from the fragment cache, which
# never asks, costs none.
class HardpointTree
  def self.attach(records)
    new(records) if records.any?
    records
  end

  # Slots, or the parts and modules whose ports are listed.
  def initialize(records)
    @parents = records + records.grep(Hardpoint).filter_map { |hardpoint| hardpoint.facts.component }
    @parents.each { |parent| parent.hardpoint_tree = self }
  end

  def children_of(parent)
    children.fetch([parent.class.polymorphic_name, parent.id], [])
  end

  private def children
    @children ||= begin
      rows = of_parents.in_build.includes(Hardpoint::RENDERED).to_a

      self.class.attach(rows)
      rows.group_by { |row| [row.parent_type, row.parent_id] }
    end
  end

  private def of_parents
    @parents.group_by { |parent| parent.class.polymorphic_name }
      .map { |type, parents| Hardpoint.where(parent_type: type, parent_id: parents.map(&:id).uniq) }
      .reduce(:or)
  end
end
