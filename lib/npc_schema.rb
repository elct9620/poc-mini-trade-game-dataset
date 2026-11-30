# frozen_string_literal: true

##
# = NpcSchema
# Builds the JSON schemas of the extract and render replies for a turn's registered variables. The game sends
# them as response_format, so decoding cannot leave the reply's shape, and evaluation builds the same ones.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
module NpcSchema
  # Slots the game fills in a render message; the model writes no number, currency word, or item name itself.
  MESSAGE_SLOTS = %w[{price} {offer} {currency} {item}].freeze
  # Slots the game fills with a number. Taiwan writing puts a half-width space between Chinese and a number,
  # so these alone may carry a space on either side; a space anywhere else stays out.
  NUMBER_SLOTS = %w[{price} {offer}].freeze
  NOTE_SLOTS = %w[{item}].freeze

  # Characters text may use besides slots: CJK ideographs and full-width punctuation. Digits are left out,
  # so a number can only come from a slot, and the foreign-script fragments a small model drifts into cannot appear.
  MESSAGE_CHARACTERS = "一-鿿，。、！？：；「」『』（）…—～"
  ATTITUDES = %w[polite plain mild severe].freeze
  TOPICS = { named: %w[people place], unnamed: %w[self news trade] }.freeze
  NULL = { 'type' => 'null' }.freeze

  module_function

  # Returns the extract reply schema. Each branch is one intent's shape, with the same fields in the same order,
  # so only an inquiry carries a topic, only a people or place inquiry names a variable, and a threat is severe.
  def extract(ids = [])
    subjects = { 'anyOf' => [{ 'type' => 'string', 'enum' => ids }, NULL] }
    subjects = NULL if ids.empty?
    note = text(NOTE_SLOTS + slots(ids))
    {
      'anyOf' => [
        branch('inquire', ATTITUDES, NULL, { 'type' => 'string', 'enum' => TOPICS[:named] }, subjects, note),
        branch('inquire', ATTITUDES, NULL, { 'type' => 'string', 'enum' => TOPICS[:unnamed] }, NULL, note),
        branch('offer', ATTITUDES, { 'type' => 'integer', 'minimum' => 1 }, NULL, NULL, note),
        branch('threat', %w[severe], NULL, NULL, NULL, note),
        branch(%w[haggle chat], ATTITUDES, NULL, NULL, NULL, note)
      ]
    }
  end

  # Returns the render reply schema: a message of message characters and the turn's slots, number slots spaced.
  # A turn offers {price} only when the game's action carries a price and {offer} only when the player named one,
  # so the model cannot write a number slot the game has no value for.
  def render(ids = [], price: true, offer: true)
    {
      'type' => 'object',
      'properties' => { 'message' => text(message_slots(price, offer) + slots(ids)) },
      'required' => %w[message],
      'additionalProperties' => false
    }
  end

  # Returns the Regexp a whole message must match for the turn's variables and number slots.
  def message_pattern(ids = [], price: true, offer: true)
    /\A#{body(message_slots(price, offer) + slots(ids))}\z/
  end

  # Returns the Regexp a whole note must match for the turn's variables.
  def note_pattern(ids = [])
    /\A#{body(NOTE_SLOTS + slots(ids))}\z/
  end

  def branch(intent, attitudes, offer, topic, subject, note)
    {
      'type' => 'object',
      'properties' => {
        'intent' => intent.is_a?(Array) ? { 'type' => 'string', 'enum' => intent } : { 'const' => intent },
        'attitude' => { 'type' => 'string', 'enum' => attitudes },
        'offer' => offer, 'topic' => topic, 'subject' => subject, 'note' => note
      },
      'required' => %w[intent attitude offer topic subject note],
      'additionalProperties' => false
    }
  end

  def text(slot_list)
    { 'type' => 'string', 'pattern' => "^#{body(slot_list)}$" }
  end

  def body(slot_list)
    slots = slot_list.map { |slot| NUMBER_SLOTS.include?(slot) ? " ?#{Regexp.escape(slot)} ?" : Regexp.escape(slot) }
    "([#{MESSAGE_CHARACTERS}]|#{slots.join('|')})+"
  end

  def slots(ids)
    ids.map { |id| "{#{id}}" }
  end

  def message_slots(price, offer)
    MESSAGE_SLOTS.reject { |slot| (slot == '{price}' && !price) || (slot == '{offer}' && !offer) }
  end

  private_class_method :branch, :text, :body, :slots, :message_slots
end
