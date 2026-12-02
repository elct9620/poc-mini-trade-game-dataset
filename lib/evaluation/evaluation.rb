# frozen_string_literal: true

require_relative '../currency'
require_relative '../names'
require_relative '../npc_prompt'
require_relative '../npc_schema'
require_relative '../variables'
require_relative 'judge'
require_relative 'slices'
require_relative 'summary'

##
# = Evaluation
# Makes both NPC calls for every row of a split and checks each reply against the row.
# Prompts use the test currencies and names with full history, as a test conversion does, and each call sends
# the reply schema of its turn. A recall row is asked again without history, to see whether history was used.
# Uses dependency injection to accept the dataset and one inference client per call.
#
# == Reference
# - {docs/tools/evaluation.md}[docs/tools/evaluation.md]
##
class Evaluation
  # Creates a new Evaluation instance.
  #
  # dataset - The rows to evaluate.
  # extract_client - An object that responds to complete(messages, schema:, name:) for the extract call.
  # render_client - The same for the render call.
  # collision - true scores only rows whose line names the item, with the item's word as the currency.
  # parallel - How many rows are asked at once; the server needs as many slots for the requests to overlap.
  def initialize(dataset, extract_client, render_client, collision: false, parallel: 1)
    @dataset = dataset
    @extract_client = extract_client
    @render_client = render_client
    @collision = collision
    @parallel = parallel
  end

  # Executes the evaluation.
  #
  # Returns one hash per row, in row order, with both replies, their checks, and the turn's latency in seconds.
  # Rows are independent, since each prompt takes its history from the dataset, so they can be asked concurrently.
  def execute
    queue = Queue.new
    rows.each_with_index { |row, index| queue << [row, index] }
    queue.close
    results = []
    Array.new(@parallel) do
      Thread.new { while (row, index = queue.pop) do results[index] = evaluate(row) end }
    end.each(&:join)
    results
  end

  # Returns the summary of results; see Evaluation::Summary.
  def self.summary(results)
    Summary.call(results)
  end

  private

  def evaluate(row)
    currency = @collision ? Currency.collision(row) : Currency.pick(row, Currency::TEST)
    names = Names.pick(row, Names::TEST)
    (extract, render), latency = timed { [ask(:extract, row, currency, names), ask(:render, row, currency, names)] }
    result = { 'id' => row['id'], 'currency' => currency, 'extract_reply' => extract, 'render_reply' => render,
               'extract' => Judge.extract(row, extract), 'render' => Judge.render(row, render, currency, names),
               'latency' => latency, 'slices' => Slices.of(row) }
    recall(result, row, currency, names)
  end

  def rows
    all = @dataset.map(&:to_h)
    @collision ? all.select { |row| Currency.collides?(row) } : all
  end

  def ask(call, row, currency, names, history: NpcPrompt::HISTORY_LIMIT)
    client = call == :extract ? @extract_client : @render_client
    messages = NpcPrompt.public_send(call, row, currency, names: names, history: history)[0..-2]
    ids = Variables.parse(row['vars']).keys
    schema = call == :extract ? NpcSchema.extract(ids) : NpcSchema.render(ids, **Judge.number_slots(row))
    client.complete(messages, schema: schema, name: call.to_s)
  end

  # Adds history_used to the call a recall row depends on, from a second ask without history.
  def recall(result, row, currency, names)
    %i[extract render].each { |call| result[call.to_s]['history_used'] = nil }
    call = row['recall'].to_s
    return result if call.empty?

    without = ask(call.to_sym, row, currency, names, history: 0)
    result["#{call}_without_history"] = without
    result[call]['history_used'] = Judge.history_used(row, call, result["#{call}_reply"], without)
    result
  end

  def timed
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    value = yield
    [value, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started]
  end
end
