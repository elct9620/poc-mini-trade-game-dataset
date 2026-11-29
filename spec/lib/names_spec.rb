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
