# frozen_string_literal: true

require 'spec_helper'
require 'json'
require_relative '../../support/rows'
require_relative '../../../lib/evaluation/judge'

RSpec.describe Evaluation::Judge do
  describe '.extract' do
    subject(:checks) { described_class.extract(row, reply) }

    let(:row) { VALID_ROW }

    context 'when every field matches' do
      let(:reply) { '{"intent":"offer","attitude":"plain","offer":3619,"topic":null,"subject":null,"note":"出價，說只有這麼多"}' }

      it 'is expected to pass every check' do
        expect(checks).to eq('json_valid' => true, 'intent_match' => true, 'attitude_match' => true, 'offer_match' => true,
                             'extract_match' => true, 'topic_match' => true, 'subject_match' => true, 'note_clean' => true)
      end
    end

    context 'when an inquiry names another registered person' do
      let(:row) { VALID_ROW.merge('intent' => 'inquire', 'offer' => '', 'topic' => 'people', 'subject' => 'person1', 'vars' => 'person1=老吳;person2=阿月') }
      let(:reply) { '{"intent":"inquire","attitude":"plain","offer":null,"topic":"people","subject":"person2","note":"問{person2}在哪"}' }

      it { is_expected.to include('extract_match' => true, 'topic_match' => true, 'subject_match' => false, 'note_clean' => true) }
    end

    context 'when the note writes a number or runs long' do
      let(:reply) { %({"intent":"offer","attitude":"plain","offer":3619,"topic":null,"subject":null,"note":"#{note}"}) }

      context 'with digits' do
        let(:note) { '出價3619' }

        it { is_expected.to include('note_clean' => false) }
      end

      context 'with more than twenty characters' do
        let(:note) { '出價並且說只有這麼多錢了真的不能再多了拜託拜託' }

        it { is_expected.to include('note_clean' => false) }
      end
    end

    context 'when the attitude differs' do
      let(:reply) { '{"intent":"offer","attitude":"polite","offer":3619}' }

      it { is_expected.to include('attitude_match' => false, 'extract_match' => false) }
    end

    context 'when a line without a price gets a null offer' do
      let(:row) { VALID_ROW.merge('intent' => 'chat', 'offer' => '') }
      let(:reply) { '{"intent":"chat","attitude":"plain","offer":null}' }

      it { is_expected.to include('offer_match' => true) }
    end

    context 'when the reply leaves out the offer' do
      let(:row) { VALID_ROW.merge('intent' => 'chat', 'offer' => '') }
      let(:reply) { '{"intent":"chat","attitude":"plain"}' }

      it { is_expected.to include('offer_match' => false) }
    end

    context 'when the reply is not a JSON object' do
      let(:reply) { 'offer' }

      it { expect(checks.values).to all(be(false)) }
    end
  end

  describe '.history_used' do
    let(:row) { VALID_ROW.merge('recall' => recall, 'intent' => 'inquire', 'topic' => 'people', 'subject' => 'person1') }
    let(:with) { '{"intent":"inquire","topic":"people","subject":"person1","note":"問他"}' }

    context 'when an extract recall row is right with history and wrong without' do
      let(:recall) { 'extract' }

      it { expect(described_class.history_used(row, 'extract', with, with.sub('"person1"', 'null'))).to be(true) }
      it { expect(described_class.history_used(row, 'render', 'a', 'b')).to be_nil }
    end

    context 'when an extract recall row is right even without history' do
      let(:recall) { 'extract' }

      it { expect(described_class.history_used(row, 'extract', with, with.sub('問他', '問人'))).to be(false) }
    end

    context 'when an extract recall row is wrong with history' do
      let(:recall) { 'extract' }

      it { expect(described_class.history_used(row, 'extract', with.sub('"person1"', '"person2"'), with.sub('"person1"', 'null'))).to be(false) }
    end

    context 'when a render recall row changes its message' do
      let(:recall) { 'render' }

      it { expect(described_class.history_used(row, 'render', '{"message":"剛說過了"}', '{"message":"在東街"}')).to be(true) }
    end

    context 'when the row is not a recall row' do
      let(:recall) { '' }

      it { expect(described_class.history_used(row, 'extract', with, with)).to be_nil }
    end
  end

  describe '.number_slots' do
    it { expect(described_class.number_slots(VALID_ROW)).to eq(price: true, offer: true) }
    it { expect(described_class.number_slots(VALID_ROW.merge('action_price' => '', 'offer' => ''))).to eq(price: false, offer: false) }
  end

  describe '.render' do
    subject(:checks) { described_class.render(row, JSON.generate('message' => message), '星幣') }

    let(:row) { VALID_ROW }

    context 'when the message writes the price and currency as slots' do
      let(:message) { '差太多了，{price}{currency}，這已經很低了。' }

      it 'is expected to pass every check and name no currency itself' do
        expect(checks).to eq('json_valid' => true, 'message_clean' => true, 'message_traditional' => true,
                             'currency_foreign' => false, 'price_said' => true, 'currency_own' => true,
                             'name_said' => nil, 'name_foreign' => false)
      end
    end

    context 'when the message writes the currency word itself' do
      let(:message) { '差太多了，{price}星幣。' }

      it { is_expected.to include('currency_foreign' => true, 'currency_own' => false) }
    end

    context 'when the message writes the currency word itself after a spaced price' do
      let(:message) { '差太多了，{price} 星幣。' }

      it { is_expected.to include('currency_foreign' => true) }
    end

    context 'when a talk turn without a price writes the price slot' do
      let(:row) { VALID_ROW.merge('intent' => 'chat', 'offer' => '', 'action' => 'talk', 'action_price' => '') }
      let(:message) { '別家的罐子一般 {price} {currency}。' }

      it { is_expected.to include('message_clean' => false, 'price_said' => nil) }
    end

    context 'when a currency word is an ordinary noun in the message' do
      let(:message) { '靠裡面的紅寶石軸承，{price}{currency}。' }

      it { is_expected.to include('currency_foreign' => false) }
    end

    context 'when the message writes the price in digits' do
      let(:message) { '差太多了，4606{currency}。' }

      it { is_expected.to include('message_clean' => false, 'price_said' => false) }
    end

    context 'when the message drifts into Latin or simplified characters' do
      let(:message) { '这个 ok，{price}{currency}。' }

      it { is_expected.to include('message_clean' => false, 'message_traditional' => false) }
    end

    context 'when the message leaves out the price' do
      let(:message) { '差太多了，再加一點吧。' }

      it { is_expected.to include('price_said' => false) }
    end

    context 'when the action has no price and the reference names no currency' do
      let(:row) { VALID_ROW.merge('action' => 'talk', 'action_price' => '', 'message' => '慢走。') }
      let(:message) { '慢走。' }

      it { is_expected.to include('price_said' => nil, 'currency_own' => nil) }
    end

    context 'when the reference names a registered person' do
      subject(:checks) { described_class.render(row, JSON.generate('message' => message), '星幣', { 'person1' => '藥師阿月' }) }

      let(:row) do
        VALID_ROW.merge('vars' => 'person1=鐵匠老吳', 'action' => 'talk', 'action_price' => '', 'message' => '鐵匠老吳搬走了。')
      end

      context 'with the slot' do
        let(:message) { '{person1}搬走了。' }

        it { is_expected.to include('message_clean' => true, 'name_said' => true, 'name_foreign' => false) }
      end

      context 'with the sample name written out' do
        let(:message) { '藥師阿月搬走了。' }

        it { is_expected.to include('name_said' => false, 'name_foreign' => true) }
      end
    end

    context 'when the reply is not a JSON object' do
      subject(:checks) { described_class.render(row, 'message', '星幣') }

      it { is_expected.to include('json_valid' => false, 'message_clean' => false, 'currency_foreign' => true) }
    end
  end
end
