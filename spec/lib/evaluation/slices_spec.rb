# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/evaluation/slices'

RSpec.describe Evaluation::Slices do
  describe '.of' do
    subject(:slices) { described_class.of(row) }

    context 'when a later offer writes digits with the currency' do
      let(:row) { VALID_ROW }

      it 'is expected to name its labels, offer form, context, and render cell' do
        expect(slices).to eq(%w[intent:offer attitude:plain offer:digits offer:below-price history:none cell:counter/neutral relationship:allied])
      end
    end

    context 'when a first-turn offer writes the number without a unit' do
      let(:row) { VALID_ROW.merge('turn' => '1', 'input' => '3619吧', 'message' => '4606金幣。') }

      it { is_expected.to include('offer:no-unit', 'offer:first-turn', 'line:short') }
      it { is_expected.not_to include('slot:offer') }
    end

    context 'when an offer meets the price' do
      let(:row) { VALID_ROW.merge('offer' => '5170', 'input' => '5170金幣') }

      it { is_expected.to include('offer:at-price') }
    end

    context 'when an offer goes above the price' do
      let(:row) { VALID_ROW.merge('offer' => '5500', 'input' => '5500金幣，多的不用找') }

      it { is_expected.to include('offer:above-price') }
    end

    context 'when an offer writes Chinese numerals' do
      let(:row) { VALID_ROW.merge('input' => '三千六百一十九金幣') }

      it { is_expected.to include('offer:numerals') }
    end

    context 'when an inquiry asks about a name the game never registered' do
      let(:row) do
        VALID_ROW.merge('intent' => 'inquire', 'offer' => '', 'topic' => 'people', 'note' => '問某個陌生人在哪', 'info' => '',
                        'action' => 'talk', 'action_price' => '', 'message' => '沒聽過這個人。')
      end

      it { is_expected.to include('topic:people', 'subject:unregistered', 'info:none') }
    end

    context 'when an inquiry names a registered person and the reply says the name' do
      let(:row) do
        VALID_ROW.merge('intent' => 'inquire', 'offer' => '', 'topic' => 'people', 'subject' => 'person1', 'vars' => 'person1=鐵匠老吳',
                        'info' => '鐵匠老吳搬走了', 'action' => 'talk', 'action_price' => '', 'message' => '鐵匠老吳搬走了。')
      end

      it { is_expected.to include('subject:registered', 'info:given', 'slot:person') }
    end

    context 'when a recall row carries a long history' do
      let(:row) { VALID_ROW.merge('recall' => 'extract', 'history' => Array.new(4) { {} }) }

      it { is_expected.to include('history:long', 'recall:extract') }
    end
  end
end
