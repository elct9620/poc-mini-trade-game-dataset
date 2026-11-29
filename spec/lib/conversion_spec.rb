# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'stringio'
require_relative '../support/rows'
require_relative '../../lib/conversion'
require_relative '../../lib/currency'
require_relative '../../lib/names'

RSpec.describe Conversion do
  describe '#execute' do
    subject(:execute) { described_class.new(rows, io, split: split).execute }

    let(:io) { StringIO.new }
    let(:lines) { io.string.lines.map { |line| JSON.parse(line)['messages'] } }
    let(:currencies) { lines.map { |messages| messages[0]['content'][/currency: (\S+)/, 1] } }
    let(:rows) { [VALID_ROW, VALID_ROW.merge('id' => '2', 'item_name' => '舊電路板')] }
    let(:entries) do
      Array.new(10) { |i| { 'intent' => 'offer', 'attitude' => 'plain', 'note' => "出價#{'再' * i}", 'action' => 'counter', 'item_name' => '林語豎琴' } }
    end
    let(:kept) { ->(messages) { messages[0]['content'].scan(/^- offer/).size } }

    context 'when the split is test' do
      let(:split) { 'test' }

      it { is_expected.to eq(4) }

      it 'is expected to write every extract sample, then every render sample' do
        execute
        expect(lines.map { |messages| messages[0]['content'][/# Task\n(\w+)/, 1] }).to eq(%w[extract extract render render])
      end

      it 'is expected to use only test currencies' do
        execute
        expect(currencies).to all(satisfy { |c| Currency::TEST.include?(c) })
      end

      context 'when a row registers a person' do
        let(:rows) { [VALID_ROW.merge('vars' => 'person1=藥師阿月')] }

        it 'is expected to name the person from the test pool' do
          execute
          expect(lines.map { |messages| messages[0]['content'][/- person1: (\S+)/, 1] }).to all(satisfy { |n| Names::TEST['person'].include?(n) })
        end
      end

      context 'when a row has more history than a prompt holds' do
        let(:rows) { [VALID_ROW.merge('history' => entries)] }

        it 'is expected to keep the newest entries up to the limit' do
          execute
          expect(lines.map(&kept)).to all(eq(NpcPrompt::HISTORY_LIMIT))
        end
      end
    end

    context 'when the split is train' do
      let(:split) { 'train' }

      it 'is expected to use only train currencies' do
        execute
        expect(currencies).to all(satisfy { |c| Currency::TRAIN.include?(c) })
      end

      it 'is expected to write no identical samples' do
        execute
        expect(lines.uniq.size).to eq(lines.size)
      end

      context 'when rows carry history' do
        let(:rows) { Array.new(12) { |i| VALID_ROW.merge('id' => i.to_s, 'item_name' => "貨#{i}", 'history' => entries.first(5)) } }

        it 'is expected to cut history to random lengths within what each row has' do
          execute
          expect(lines.map(&kept)).to all(be_between(0, 5))
          expect(lines.map(&kept).uniq.size).to be > 1
        end
      end

      context 'when a recall row carries history' do
        let(:rows) { [VALID_ROW.merge('recall' => 'render', 'turn' => '7', 'history' => entries.first(5))] }

        it 'is expected to keep its full history' do
          execute
          expect(lines.map(&kept)).to all(eq(5))
        end
      end
    end

    context 'when two rows would write the same sample' do
      let(:rows) { [VALID_ROW, VALID_ROW.merge('id' => '2')] }
      let(:split) { 'test' }

      it { is_expected.to eq(2) }
    end

    context 'when the dataset is empty' do
      let(:rows) { [] }
      let(:split) { 'test' }

      it { is_expected.to eq(0) }
    end
  end
end
