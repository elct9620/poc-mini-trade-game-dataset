# frozen_string_literal: true

##
# = Variables
# Reads a row's `vars` column, the people and places the game registered for the turn, written as
# `person1=鐵匠老吳;place1=東街`.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
module Variables
  ID = /\A(?:person|place)[1-9]\d*\z/
  PAIR = /\A(?<id>[^=;]+)=(?<name>[^=;]+)\z/

  module_function

  # Returns the variables as an id-to-name Hash, empty when none are registered,
  # or nil when the text is malformed.
  def parse(text)
    return {} if text.to_s.strip.empty?

    pairs = text.split(';').map { |pair| PAIR.match(pair) }
    return nil if pairs.any? { |pair| pair.nil? || !pair[:id].match?(ID) }

    variables = pairs.to_h { |pair| [pair[:id], pair[:name]] }
    variables.size == pairs.size ? variables : nil
  end
end
