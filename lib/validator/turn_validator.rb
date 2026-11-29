# frozen_string_literal: true

require_relative '../validation_error'
require_relative 'base_validator'

module Validator
  ##
  # = TurnValidator
  # Validates that a later turn follows an earlier turn of its dialogue, so its previous turn and history exist,
  # and that a recall row has a turn older than the previous one for its history to hold.
  # Reads the previous turn the Dataset attaches to each row.
  #
  # == Reference
  # - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
  ##
  class TurnValidator < BaseValidator
    RECALLS = ['', 'extract', 'render'].freeze

    # Validates the row's place in its dialogue.
    #
    # Returns true if valid, raises ValidationError if invalid.
    def validate(row)
      turn = row['turn'].to_i
      if turn > 1 && row['previous_player'].nil?
        raise ValidationError, "Turn #{turn} does not follow turn #{turn - 1}"
      end
      recall = row['recall'].to_s
      raise ValidationError, "Invalid recall '#{recall}'" unless RECALLS.include?(recall)
      raise ValidationError, 'Recall needs a turn before the previous one' if !recall.empty? && turn < 3

      true
    end
  end
end
