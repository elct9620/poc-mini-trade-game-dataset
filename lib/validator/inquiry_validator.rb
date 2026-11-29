# frozen_string_literal: true

require_relative '../validation_error'
require_relative '../variables'
require_relative 'base_validator'

module Validator
  ##
  # = InquiryValidator
  # Validates the fields of an inquiry: its topic, the variable it names, and the info the game gives.
  # Only an inquiry sets them, so each other intent leaves them empty.
  #
  # == Reference
  # - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
  ##
  class InquiryValidator < BaseValidator
    TOPICS = %w[self people place news trade].freeze
    NAMED_TOPICS = %w[people place].freeze

    # Validates the row's inquiry fields.
    #
    # Returns true if valid, raises ValidationError if invalid.
    def validate(row)
      variables = Variables.parse(row['vars'])
      raise ValidationError, "Invalid vars '#{row['vars']}'" if variables.nil?

      inquiry = row['intent'] == 'inquire'
      raise ValidationError, "'topic' must be set only for intent 'inquire'" if inquiry == blank?(row['topic'])
      raise ValidationError, "Invalid topic '#{row['topic']}'" if inquiry && !TOPICS.include?(row['topic'])
      raise ValidationError, "'info' must be set only for intent 'inquire'" if !inquiry && !blank?(row['info'])

      validate_subject(row, variables)
      true
    end

    private

    def validate_subject(row, variables)
      return if blank?(row['subject'])
      raise ValidationError, "'subject' must be set only for topic people or place" unless NAMED_TOPICS.include?(row['topic'])
      raise ValidationError, "Unknown variable '#{row['subject']}'" unless variables.key?(row['subject'])
    end

    def blank?(value)
      value.nil? || value.to_s.strip.empty?
    end
  end
end
