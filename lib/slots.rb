# frozen_string_literal: true

require_relative 'variables'

##
# = Slots
# Turns the values the game owns into the slots the model writes: the action price, the player's offer,
# the currency word, the item name, and each registered name. Dataset text keeps literal values;
# conversion slots it, so the model never writes a value the game owns.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
module Slots
  module_function

  # Returns the row's render message with every value as a slot. The price goes first,
  # so an offer equal to the price becomes {price}.
  def message(row)
    text = row['message'].to_s
    { 'action_price' => '{price}', 'offer' => '{offer}' }.each do |column, slot|
      text = text.gsub(/(?<!\d)#{Regexp.escape(row[column])}(?!\d)/, slot) unless row[column].to_s.empty?
    end
    text = text.gsub(row['currency'], '{currency}') unless row['currency'].to_s.empty?
    names(text, row)
  end

  # Returns the text with the row's item name as {item} and each registered name as its variable,
  # longest first so a name inside another stays whole.
  def names(text, row)
    pairs = Variables.parse(row['vars']).map { |id, name| [name, "{#{id}}"] }
    pairs << [row['item_name'], '{item}'] unless row['item_name'].to_s.empty?
    pairs.sort_by { |name, _| -name.size }.reduce(text.to_s) { |slotted, (name, slot)| slotted.gsub(name, slot) }
  end
end
