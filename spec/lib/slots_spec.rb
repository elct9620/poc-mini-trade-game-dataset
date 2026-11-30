# frozen_string_literal: true

require 'spec_helper'
require_relative '../support/rows'
require_relative '../../lib/slots'

RSpec.describe Slots do
  describe '.message' do
    subject { described_class.message(row) }

    context 'when the message names the player offer and the counter' do
      let(:row) { VALID_ROW.merge('message' => '3619 金幣太少了，4606 金幣。') }

      it { is_expected.to eq('{offer} {currency}太少了，{price} {currency}。') }
    end

    context 'when the NPC sells at the player offer' do
      let(:row) { VALID_ROW.merge('action' => 'sell', 'action_price' => '3619', 'message' => '好，3619 金幣成交。') }

      it { is_expected.to eq('好，{price} {currency}成交。') }
    end

    context 'when a number contains the price' do
      let(:row) { VALID_ROW.merge('action_price' => '46', 'offer' => '', 'message' => '4606 金幣，不是 46 金幣。') }

      it { is_expected.to eq('4606 {currency}，不是 {price} {currency}。') }
    end

    context 'when the message names the item and a registered person' do
      let(:row) { VALID_ROW.merge('vars' => 'person1=鐵匠老吳', 'message' => '林語豎琴是鐵匠老吳修的，4606 金幣。') }

      it { is_expected.to eq('{item}是{person1}修的，{price} {currency}。') }
    end
  end

  describe '.names' do
    subject { described_class.names(text, VALID_ROW.merge('vars' => vars)) }

    context 'when one registered name holds another' do
      let(:vars) { 'place1=東街;place2=東街市場' }
      let(:text) { '東街市場在東街盡頭' }

      it { is_expected.to eq('{place2}在{place1}盡頭') }
    end

    context 'when nothing is registered' do
      let(:vars) { nil }
      let(:text) { '問林語豎琴是誰做的' }

      it { is_expected.to eq('問{item}是誰做的') }
    end
  end
end
