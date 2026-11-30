# frozen_string_literal: true

require 'json'
require_relative '../currency'
require_relative '../npc_schema'
require_relative '../slots'
require_relative '../variables'
require_relative 'simplified_characters'

class Evaluation
  ##
  # = Evaluation::Judge
  # Checks the extract and render replies of a row against the row. A metric is nil when it does not apply.
  #
  # == Reference
  # - {docs/tools/evaluation.md}[docs/tools/evaluation.md]
  ##
  module Judge
    KNOWN_CURRENCIES = (Currency::TRAIN + Currency::TEST).freeze
    # A currency word written right after a number slot, with or without the space that sets the number apart,
    # replaces the {currency} slot. Elsewhere the same word can be an ordinary noun, such as 寶石 in 紅寶石軸承,
    # so it is not counted.
    CURRENCY_AFTER_SLOT = /\{(?:price|offer)\} ?(?:#{KNOWN_CURRENCIES.map { |word| Regexp.escape(word) }.join('|')})/
    VARIABLE_SLOT = /\{(?:person|place)\d+\}/
    NOTE_LIMIT = 20

    module_function

    # Returns the number slots the row's turn offers the render call: {price} when the action carries a price,
    # {offer} when the player named one. Evaluation asks with the same schema the game sends.
    def number_slots(row)
      { price: !row['action_price'].to_s.empty?, offer: !row['offer'].to_s.empty? }
    end

    # Returns the extract checks: the reply's fields against the row's columns. extract_match keeps to intent,
    # attitude, and offer, so the gate stays comparable; topic, subject, and note are reported beside it.
    def extract(row, reply)
      actual = parse_object(reply)
      offer = row['offer'].to_s.empty? ? nil : Integer(row['offer'])
      checks = {
        'intent_match' => actual&.dig('intent') == row['intent'],
        'attitude_match' => actual&.dig('attitude') == row['attitude'],
        'offer_match' => !actual.nil? && actual.key?('offer') && actual['offer'] == offer
      }
      { 'json_valid' => !actual.nil? }.merge(checks).merge(
        'extract_match' => checks.values.all?,
        'topic_match' => !actual.nil? && actual['topic'] == presence(row['topic']),
        'subject_match' => !actual.nil? && actual['subject'] == presence(row['subject']),
        'note_clean' => note_clean?(row, actual&.dig('note'))
      )
    end

    # Returns the render checks: the reply's message against the slots the row's reference message holds.
    # A currency word after a number slot, or a registered name written out, is foreign, since the game writes
    # both through slots.
    #
    # names - The names the sample's variables took, which the message must never write itself.
    def render(row, reply, _currency, names = {})
      message = parse_object(reply)&.dig('message')
      text = message.is_a?(String) ? message : nil
      reference = Slots.message(row)
      {
        'json_valid' => !parse_object(reply).nil?,
        'message_clean' => !text.nil? && NpcSchema.message_pattern(Variables.parse(row['vars']).keys, **number_slots(row)).match?(text),
        'message_traditional' => !text.nil? && text.each_char.none? { |char| SIMPLIFIED_CHARACTERS.key?(char) },
        'currency_foreign' => text.nil? || CURRENCY_AFTER_SLOT.match?(text),
        'price_said' => row['action_price'].to_s.empty? ? nil : !text.nil? && text.include?('{price}'),
        'currency_own' => row['message'].to_s.include?(row['currency'].to_s) ? !text.nil? && text.include?('{currency}') : nil,
        'name_said' => reference.match?(VARIABLE_SLOT) ? !text.nil? && text.match?(VARIABLE_SLOT) : nil,
        'name_foreign' => text.nil? || names.values.any? { |name| text.include?(name) }
      }
    end

    # Returns whether a recall row needed its history. An extract recall row counts when its labels are right with
    # history and wrong without, so a lucky guess without history is not mistaken for reading it; a render recall
    # row counts when its message changed, since a message has no single right answer. nil for any other row or call.
    def history_used(row, call, with_history, without_history)
      return nil unless row['recall'].to_s == call.to_s

      return with_history.to_s != without_history.to_s if call.to_s == 'render'

      expected = { 'intent' => row['intent'], 'topic' => presence(row['topic']), 'subject' => presence(row['subject']) }
      parse_object(with_history)&.slice(*expected.keys) == expected && parse_object(without_history)&.slice(*expected.keys) != expected
    end

    def note_clean?(row, note)
      return false unless note.is_a?(String)

      NpcSchema.note_pattern(Variables.parse(row['vars']).keys).match?(note) && note.gsub(VARIABLE_SLOT, '_').gsub('{item}', '_').size <= NOTE_LIMIT
    end

    def presence(value)
      value.to_s.strip.empty? ? nil : value
    end

    def parse_object(reply)
      data = JSON.parse(reply.to_s)
      data.is_a?(Hash) ? data : nil
    rescue JSON::ParserError
      nil
    end

    private_class_method :note_clean?, :presence, :parse_object
  end
end
