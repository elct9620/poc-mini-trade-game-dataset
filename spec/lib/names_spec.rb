# frozen_string_literal: true

require 'spec_helper'
require 'csv'
require_relative '../../lib/names'
require_relative '../../lib/variables'

RSpec.describe Names do
  describe 'TRAIN and TEST' do
    let(:train) { described_class::TRAIN.values.flatten }
    let(:test) { described_class::TEST.values.flatten }

    it 'is expected to share no name between the pools' do
      expect(train & test).to be_empty
    end

    it 'is expected to list each name once' do
      expect((train + test).uniq.size).to eq(train.size + test.size)
    end

    it 'is expected to register only test names in the held-out splits' do
      names = %w[validation test].flat_map do |split|
        CSV.read(File.expand_path("../../#{split}.csv", __dir__), headers: true).flat_map { |row| Variables.parse(row['vars']).values }
      end
      expect(names - test).to be_empty
    end
  end
end

RSpec.describe Names, '.pick' do
  subject(:pick) { described_class.pick(row, Names::TRAIN) }

  let(:row) { { 'item_name' => '林語豎琴', 'dialogue' => '7', 'vars' => 'person1=藥師阿月;person2=船長海德;place1=舊港', 'input' => '你好' } }

  it { expect(pick.keys).to eq(%w[person1 person2 place1]) }
  it { expect(pick.values.uniq.size).to eq(3) }
  it { expect(pick['place1']).to satisfy { |name| Names::TRAIN['place'].include?(name) } }

  it 'is expected to keep one dialogue in one set of names' do
    expect(described_class.pick(row.merge('input' => '再見'), Names::TRAIN)).to eq(pick)
  end

  it 'is expected to move each copy to other names' do
    expect(described_class.pick(row, Names::TRAIN, 1)).not_to eq(pick)
  end

  it 'is expected to skip a pool name the line already says' do
    said = Names::TRAIN['person'].first(23).join
    expect(described_class.pick(row.merge('vars' => 'person1=藥師阿月', 'input' => said), Names::TRAIN)['person1'])
      .to eq(Names::TRAIN['person'].last)
  end

  it { expect(described_class.pick(row.merge('vars' => nil), Names::TRAIN)).to eq({}) }
end
