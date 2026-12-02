# frozen_string_literal: true

require_relative '../npc_prompt'
require_relative '../slots'

class Evaluation
  ##
  # = Evaluation::Slices
  # Names the learning points a row exercises, so a summary can score each one apart. An aggregate rate hides a
  # point the model has barely practised, such as an offer without a unit or a name the game never registered.
  #
  # == Reference
  # - {docs/tools/evaluation.md}[docs/tools/evaluation.md]
  ##
  module Slices
    SHORT_LINE = 6
    LONG_HISTORY = 4
    # The words the note rules give a name the game never registered.
    UNREGISTERED = /某個陌生(?:人|地點)/

    module_function

    # Returns the slice names of a row, in a stable order.
    def of(row)
      [*labels(row), *offer(row), *subject(row), *context(row), *render(row)].compact
    end

    def labels(row)
      slices = ["intent:#{row['intent']}", "attitude:#{row['attitude']}"]
      slices << "topic:#{row['topic']}" unless row['topic'].to_s.empty?
      slices
    end

    def offer(row)
      return [] unless row['intent'] == 'offer'

      line = row['input'].to_s
      form = if !line.include?(row['offer'].to_s) then 'offer:numerals'
             elsif line.include?("#{row['offer']}#{row['currency']}") then 'offer:digits'
             else 'offer:no-unit'
             end
      [form, price(row), ('offer:first-turn' if row['turn'].to_s == '1')]
    end

    # An offer above the price is a deal the player sweetens, a case bargaining data rarely shows.
    def price(row)
      case row['offer'].to_i <=> row['price'].to_i
      when 1 then 'offer:above-price'
      when 0 then 'offer:at-price'
      else 'offer:below-price'
      end
    end

    def subject(row)
      return [] unless %w[people place].include?(row['topic'])
      return ['subject:registered'] unless row['subject'].to_s.empty?

      [row['note'].to_s.match?(UNREGISTERED) ? 'subject:unregistered' : 'subject:unnamed']
    end

    def context(row)
      entries = Array(row['history']).size
      history = if entries.zero? then 'history:none'
                elsif entries >= LONG_HISTORY then 'history:long'
                else 'history:some'
                end
      [history, ('line:short' if row['input'].to_s.gsub(/[[:punct:]\s]/, '').size <= SHORT_LINE),
       ("recall:#{row['recall']}" unless row['recall'].to_s.empty?)]
    end

    def render(row)
      slices = ["cell:#{row['action']}/#{NpcPrompt.emotion(row)}", "relationship:#{row['relationship']}"]
      slices << (row['info'].to_s.empty? ? 'info:none' : 'info:given') if row['intent'] == 'inquire'
      message = Slots.message(row)
      slices + { 'person' => /\{person\d+\}/, 'place' => /\{place\d+\}/, 'item' => /\{item\}/, 'offer' => /\{offer\}/ }
               .select { |_, slot| message.match?(slot) }.keys.map { |kind| "slot:#{kind}" }
    end

    private_class_method :labels, :offer, :price, :subject, :context, :render
  end
end
