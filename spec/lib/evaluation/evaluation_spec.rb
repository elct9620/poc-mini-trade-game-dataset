# frozen_string_literal: true

require 'spec_helper'
require 'json'
require_relative '../../support/rows'
require_relative '../../../lib/evaluation/evaluation'

RSpec.describe Evaluation do
  # Answers every request with a fixed reply and records the messages it got.
  let(:fake_client) do
    Class.new do
      attr_reader :requests

      def initialize(reply)
        @reply = reply
        @requests = []
      end

      def complete(messages, schema: nil, name: nil)
        @requests << { messages: messages, schema: schema, name: name }
        @reply.is_a?(Array) ? @reply[@requests.size - 1] : @reply
      end
    end
  end
  let(:extract_client) { fake_client.new('{"intent":"offer","attitude":"plain","offer":3619,"topic":null,"subject":null,"note":"出價"}') }
  let(:render_client) { fake_client.new(JSON.generate('message' => '4606星幣。')) }

  describe '#execute' do
    subject(:results) { described_class.new([VALID_ROW], extract_client, render_client).execute }

    it { expect(results.size).to eq(1) }
    it { expect(results.first['currency']).to be_in_test_currencies }

    it 'is expected to send each call its prompt without the reference reply' do
      results
      expect([extract_client.requests.first[:messages].map { |m| m['role'] }, render_client.requests.first[:messages].last['role']])
        .to eq([%w[system user], 'user'])
    end

    it 'is expected to send each call the schema of its turn' do
      results
      expect([extract_client.requests.first[:schema], render_client.requests.first[:name]]).to eq([NpcSchema.extract([]), 'render'])
    end

    it { expect(results.first['extract']).to include('history_used' => nil) }

    it { expect(results.first['extract']).to include('extract_match' => true) }
    it { expect(results.first).to include('extract_reply', 'render_reply', 'render', 'latency') }

    def be_in_test_currencies
      satisfy { |currency| Currency::TEST.include?(currency) }
    end
  end

  describe '#execute in parallel' do
    subject(:results) { described_class.new(rows, slow_client, slow_client, parallel: 3).execute }

    let(:rows) { Array.new(6) { |index| VALID_ROW.merge('id' => "row#{index}") } }
    # Holds each request briefly and records the most requests in flight at once.
    let(:slow_client) do
      Class.new do
        attr_reader :most

        def initialize
          @lock = Mutex.new
          @open = 0
          @most = 0
        end

        def complete(_messages, schema: nil, name: nil)
          @lock.synchronize { @most = [@most, @open += 1].max }
          sleep 0.02
          @lock.synchronize { @open -= 1 }
          name == 'extract' ? '{}' : '{"message":""}'
        end
      end.new
    end

    it { expect(results.map { |result| result['id'] }).to eq(rows.map { |row| row['id'] }) }

    it 'is expected to ask several rows at once' do
      results
      expect(slow_client.most).to eq(3)
    end
  end

  describe '#execute with collision' do
    subject(:results) { described_class.new(rows, extract_client, render_client, collision: true).execute }

    let(:rows) do
      [VALID_ROW.merge('id' => 'names', 'input' => '這豎琴3619金幣。'), VALID_ROW.merge('id' => 'silent', 'previous_player' => '')]
    end

    it { expect(results.map { |result| result['id'] }).to eq(['names']) }
    it { expect(results.first['currency']).to eq('豎琴') }

    it 'is expected to write the colliding word as the unit of the offer' do
      results
      expect(extract_client.requests.first[:messages][1]['content']).to eq('這豎琴3619豎琴。')
    end
  end

  describe '#execute with a recall row' do
    subject(:results) { described_class.new([row], extract_client, render_client).execute }

    let(:row) do
      VALID_ROW.merge('turn' => '3', 'recall' => 'extract', 'intent' => 'inquire', 'offer' => '', 'topic' => 'people',
                      'subject' => 'person1', 'vars' => 'person1=鐵匠老吳;person2=藥師阿月', 'action' => 'talk', 'action_price' => '',
                      'history' => [{ 'intent' => 'inquire', 'topic' => 'people', 'attitude' => 'plain', 'note' => '問鐵匠老吳',
                                      'action' => 'talk', 'item_name' => '林語豎琴', 'vars' => 'person1=鐵匠老吳' }])
    end
    let(:extract_client) do
      fake_client.new(['{"intent":"inquire","attitude":"plain","offer":null,"topic":"people","subject":"person1","note":"問他"}',
                       '{"intent":"inquire","attitude":"plain","offer":null,"topic":"people","subject":null,"note":"問他"}'])
    end

    it 'is expected to ask extract again without history' do
      results
      expect(extract_client.requests.last[:messages][0]['content']).to include('history: none')
    end

    it { expect(results.first['extract']).to include('history_used' => true, 'subject_match' => true) }
    it { expect(results.first['render']).to include('history_used' => nil) }
    it { expect(render_client.tap { results }.requests.size).to eq(1) }
  end

  describe '.summary' do
    subject(:summary) { described_class.summary(described_class.new([VALID_ROW], extract_client, render_client).execute) }

    it { expect(summary.keys).to include('extract', 'render', 'latency_mean', 'latency_p95') }
  end
end
