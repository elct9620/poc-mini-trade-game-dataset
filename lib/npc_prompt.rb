# frozen_string_literal: true

require 'json'
require_relative 'slots'
require_relative 'variables'

##
# = NpcPrompt
# Builds the chat messages of the extract and render calls for a dataset row, in a given currency and names.
# The World and NPC sections come first and match in both calls, so the game reuses their KV cache.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
module NpcPrompt
  ROLE = 'merchant'
  EMOTION = { 'polite' => 'pleased', 'plain' => 'neutral', 'mild' => 'annoyed', 'severe' => 'angry' }.freeze
  # The most history entries a prompt carries; a game may keep fewer.
  HISTORY_LIMIT = 8
  # The characters of a person's name the player may use alone, as 老泰 for 漁夫老泰.
  SHORT_NAME = 2

  module_function

  # Returns the extract call's messages, ending with the reply the model learns.
  #
  # names - The id-to-name Hash the registered names take in this sample; empty keeps the row's names.
  # history - How many of the newest history entries to keep, at most HISTORY_LIMIT.
  def extract(row, currency, names: {}, history: HISTORY_LIMIT)
    swap = swapper(row, currency, names)
    turn = ["item: #{row['item_name']}", "price: #{row['price']}", *variables(row, names), *entries(row, history),
            *previous(row, swap)]
    reply = { 'intent' => row['intent'], 'attitude' => row['attitude'], 'offer' => integer(row['offer']),
              'topic' => presence(row['topic']), 'subject' => presence(row['subject']),
              'note' => Slots.names(row['note'], row) }
    messages(system(currency, 'extract', turn), swap.call(row['input']), JSON.generate(reply))
  end

  # Returns the render call's messages, ending with the reply the model learns.
  def render(row, currency, names: {}, history: HISTORY_LIMIT)
    swap = swapper(row, currency, names)
    info = presence(row['info'])
    turn = ["item: #{row['item_name']}", "relationship: #{row['relationship']}", "action: #{row['action']}",
            "price: #{integer(row['action_price']) || 'none'}", "player_offer: #{integer(row['offer']) || 'none'}",
            "emotion: #{emotion(row)}", "topic: #{presence(row['topic']) || 'none'}",
            "info: #{info ? Slots.names(info, row) : 'none'}", *variables(row, names), *entries(row, history)]
    reply = { 'message' => Slots.message(row) }
    messages(system(currency, 'render', turn), swap.call(row['input']), JSON.generate(reply))
  end

  # Returns the emotion the game gives render. It follows the attitude, except that a plain line reaching a sale
  # pleases, and an NPC that leaves without anger has run out of patience.
  def emotion(row)
    calm = %w[polite plain].include?(row['attitude'])
    return 'annoyed' if row['action'] == 'leave' && calm
    return 'pleased' if row['action'] == 'sell' && row['attitude'] == 'plain'

    EMOTION.fetch(row['attitude'])
  end

  # Returns one history entry as the game writes it: labels, note, action, and the info it gave, in slots.
  def entry(turn)
    labels = turn['topic'].to_s.empty? ? turn['intent'] : "#{turn['intent']}/#{turn['topic']}"
    info = presence(turn['info'])
    "- #{labels} #{turn['attitude']} #{Slots.names(turn['note'], turn)} → #{turn['action']}" \
      "#{info ? "：#{Slots.names(info, turn)}" : ''}"
  end

  def system(currency, task, turn)
    ['# World', "currency: #{currency}", '# NPC', "role: #{ROLE}", '# Task', task, '# Turn', *turn].join("\n")
  end

  def variables(row, names)
    registered = Variables.parse(row['vars'])
    return ['vars: none'] if registered.empty?

    ['vars:', *registered.map { |id, name| "- #{id}: #{names.fetch(id, name)}" }]
  end

  def entries(row, keep)
    kept = Array(row['history']).last(keep.clamp(0, HISTORY_LIMIT))
    kept.empty? ? ['history: none'] : ['history:', *kept.map { |turn| entry(turn) }]
  end

  def previous(row, swap)
    return ['previous: none'] if row['previous_player'].to_s.empty?

    ["previous_player: #{swap.call(row['previous_player'])}", "previous_npc: #{swap.call(row['previous_npc'])}"]
  end

  # Returns a lambda that rewrites the row's currency and registered names into the sample's, all in one pass,
  # so a name swapped in is never swapped again. A person is also named by a short form, the name's last two
  # characters (老泰 for 漁夫老泰), which becomes the swapped name's short form; a place keeps its full name only,
  # since its last characters are often a common noun such as 市集.
  def swapper(row, currency, names)
    registered = Variables.parse(row['vars'])
    map = registered.to_h { |id, name| [name, names.fetch(id, name)] }
    registered.each do |id, name|
      next unless id.start_with?('person') && name.size > SHORT_NAME

      map[name[-SHORT_NAME..]] ||= names.fetch(id, name)[-SHORT_NAME..]
    end
    map[row['currency']] = currency unless row['currency'].to_s.empty?
    pattern = Regexp.union(map.keys.sort_by { |word| -word.size })
    ->(text) { map.empty? ? text.to_s : text.to_s.gsub(pattern) { |word| map.fetch(word) } }
  end

  def integer(value)
    value.to_s.empty? ? nil : Integer(value)
  end

  def presence(value)
    value.to_s.strip.empty? ? nil : value
  end

  def messages(system, user, assistant)
    [
      { 'role' => 'system', 'content' => system },
      { 'role' => 'user', 'content' => user },
      { 'role' => 'assistant', 'content' => assistant }
    ]
  end

  private_class_method :system, :variables, :entries, :previous, :swapper, :integer, :presence, :messages
end
