# frozen_string_literal: true

require 'json'
require 'set'
require 'zlib'
require_relative 'npc_prompt'
require_relative 'currency'
require_relative 'names'
require_relative 'rebalancing'

##
# = Conversion
# Writes the extract and render samples of a split as chat-format JSONL for fine-tuning.
# The train split is rebalanced per call, uses train currencies and names, and samples each row's history length;
# the test split keeps every row once, uses test currencies and names, and keeps full history.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
class Conversion
  CALLS = {
    extract: ->(row) { "#{row['intent']}/#{row['attitude']}" },
    render: ->(row) { "#{row['action']}/#{NpcPrompt.emotion(row)}" }
  }.freeze
  SPLITS = { 'train' => [Currency::TRAIN, Names::TRAIN], 'test' => [Currency::TEST, Names::TEST] }.freeze
  # No inquiry topic holds more than this share of the inquire samples.
  TOPIC_SHARE = 0.3

  # Creates a new Conversion instance.
  #
  # dataset - The Dataset object to convert.
  # io - The IO object receiving JSONL lines.
  # split - 'train' or 'test'.
  def initialize(dataset, io, split:)
    @rows = dataset.map { |row| row.to_h }
    @io = io
    @split = split
    @currencies, @names = SPLITS.fetch(split)
  end

  # Executes the conversion. A sample identical to one already written is skipped, as when two dialogues open
  # with the same first turn.
  #
  # Returns the number of lines written.
  def execute
    written = Set.new
    CALLS.sum do |call, cell|
      samples(call, cell).count do |row, copy|
        messages = NpcPrompt.public_send(call, row, Currency.pick(row, @currencies, copy),
                                         names: Names.pick(row, @names, copy), history: history(row, call, copy))
        line = JSON.generate({ 'messages' => messages })
        written.add?(line) && @io.puts(line).nil?
      end
    end
  end

  private

  def samples(call, cell)
    return @rows.map { |row| [row, 0] } unless @split == 'train'

    samples = Rebalancing.new(@rows, cell).execute
    return samples unless call == :extract

    Rebalancing.cap(samples, ->(row) { row['intent'] == 'inquire' ? row['topic'] : nil }, TOPIC_SHARE)
  end

  # Returns how many history entries a sample keeps. Train cuts a row to a random length, so the model meets every
  # length; a recall row and every test row keep all, since their answer may depend on the oldest entry.
  def history(row, call, copy)
    available = [Array(row['history']).size, NpcPrompt::HISTORY_LIMIT].min
    return available if @split != 'train' || !row['recall'].to_s.empty?

    Zlib.crc32("#{row['id']}/#{call}/#{copy}") % (available + 1)
  end
end
