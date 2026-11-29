# frozen_string_literal: true

require 'spec_helper'
require_relative '../../lib/variables'

RSpec.describe Variables do
  describe '.parse' do
    subject { described_class.parse(text) }

    context 'when people and places are registered' do
      let(:text) { 'person1=鐵匠老吳;place1=東街' }

      it { is_expected.to eq('person1' => '鐵匠老吳', 'place1' => '東街') }
    end

    context 'when nothing is registered' do
      let(:text) { nil }

      it { is_expected.to eq({}) }
    end

    context 'when an id is not a person or place' do
      let(:text) { 'item1=豎琴' }

      it { is_expected.to be_nil }
    end

    context 'when a pair has no name' do
      let(:text) { 'person1=' }

      it { is_expected.to be_nil }
    end

    context 'when an id repeats' do
      let(:text) { 'person1=老吳;person1=阿明' }

      it { is_expected.to be_nil }
    end
  end
end
