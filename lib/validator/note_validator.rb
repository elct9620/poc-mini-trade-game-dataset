# frozen_string_literal: true

require_relative '../validation_error'
require_relative '../variables'
require_relative 'base_validator'

module Validator
  ##
  # = NoteValidator
  # Validates that a note stays short and holds no value the game owns, so the game can keep it as history.
  # Its length counts the item name and each registered name as one character, as their slots do.
  #
  # == Reference
  # - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
  ##
  class NoteValidator < BaseValidator
    LIMIT = 20
    # Digits, or Chinese numerals that write an amount, such as 三百 or 千二; words like 一點 or 十分 pass.
    NUMBER = /[0-9０-９]|[一二兩三四五六七八九][十百千萬]|[十百千萬][一二兩三四五六七八九]/

    # Validates the row's note.
    #
    # Returns true if valid, raises ValidationError if invalid.
    def validate(row)
      note = row['note'].to_s
      raise ValidationError, 'Note must not hold numbers' if note.match?(NUMBER)
      raise ValidationError, 'Note must not name the currency' if note.include?(row['currency'].to_s)
      raise ValidationError, "Note must be at most #{LIMIT} characters" if length(note, row) > LIMIT

      true
    end

    private

    def length(note, row)
      names = [row['item_name'], *Variables.parse(row['vars'])&.values].compact.reject(&:empty?)
      names.sort_by { |name| -name.size }.reduce(note) { |text, name| text.gsub(name, '_') }.size
    end
  end
end
