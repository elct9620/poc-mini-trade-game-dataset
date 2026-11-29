# frozen_string_literal: true

require 'csv'

##
# = Dataset
# Loads and parses CSV files for the mini trade game dataset.
# Each row gains its previous turn, taken from the row one turn earlier in the same dialogue.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
class Dataset
  include Enumerable

  # Creates a new Dataset instance.
  #
  # file_path - The path to the CSV file to load.
  def initialize(file_path)
    @file_path = file_path
  end

  # Iterates through each row in the CSV file, in file order.
  #
  # Yields each row as a CSV::Row object with 'previous_player' and 'previous_npc' set from the earlier turn,
  # or nil when the dialogue has no such turn.
  def each(&block)
    return enum_for(:each) unless block

    rows = CSV.read(@file_path, headers: true)
    turns = rows.to_h { |row| [[row['dialogue'], row['turn']], row] }
    rows.each do |row|
      previous = turns[[row['dialogue'], (row['turn'].to_i - 1).to_s]]
      row['previous_player'] = previous&.fetch('input')
      row['previous_npc'] = previous&.fetch('message')
      block.call(row)
    end
  end
end
