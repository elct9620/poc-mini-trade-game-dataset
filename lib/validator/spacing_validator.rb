# frozen_string_literal: true

require_relative '../validation_error'
require_relative 'base_validator'

module Validator
  ##
  # = SpacingValidator
  # Validates that a message sets each number apart from Chinese by a half-width space, as Taiwan writing does,
  # and holds no space elsewhere, since the reply schema allows a space only beside a number slot.
  #
  # == Reference
  # - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
  ##
  class SpacingValidator < BaseValidator
    TIGHT = /\p{Han}\d+|\d+\p{Han}/
    # A space that sets a number apart from Chinese; any other space is stray.
    SPACED = /(?<=\d) (?=\p{Han})|(?<=\p{Han}) (?=\d)/

    # Validates the row's message.
    #
    # Returns true if valid, raises ValidationError if invalid.
    def validate(row)
      message = row['message'].to_s
      tight = message[TIGHT]
      raise ValidationError, "Message number #{tight[/\d+/]} needs a space beside Chinese" if tight
      raise ValidationError, 'Message has a space away from a number' if message.gsub(SPACED, '').include?(' ')

      true
    end
  end
end
