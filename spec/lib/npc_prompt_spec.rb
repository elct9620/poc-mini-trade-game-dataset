# frozen_string_literal: true

require 'spec_helper'
require 'json'
require_relative '../support/rows'
require_relative '../../lib/npc_prompt'

RSpec.describe NpcPrompt do
  let(:shared) { "# World\ncurrency: 銀幣\n# NPC\nrole: merchant\n" }

  let(:inquiry) do
    VALID_ROW.merge('intent' => 'inquire', 'offer' => '', 'topic' => 'people', 'subject' => 'person1', 'attitude' => 'polite',
                    'vars' => 'person1=鐵匠老吳;place1=東街', 'input' => '請問鐵匠老吳還在東街嗎？', 'note' => '問鐵匠老吳在不在東街',
                    'info' => '鐵匠老吳搬去東街了', 'action' => 'talk', 'action_price' => '', 'message' => '鐵匠老吳搬去東街了喔。',
                    'previous_npc' => '鐵匠老吳的手藝不錯。',
                    'history' => [{ 'intent' => 'haggle', 'topic' => nil, 'attitude' => 'plain', 'note' => '問林語豎琴價格',
                                    'action' => 'counter', 'info' => nil, 'item_name' => '林語豎琴', 'vars' => 'person1=鐵匠老吳' },
                                  { 'intent' => 'inquire', 'topic' => 'place', 'attitude' => 'plain', 'note' => '問東街怎麼走',
                                    'action' => 'talk', 'info' => '東街在北門旁', 'item_name' => '林語豎琴',
                                    'vars' => 'person1=鐵匠老吳;place1=東街' }])
  end
  let(:names) { { 'person1' => '藥師阿月', 'place1' => '舊港' } }

  describe '.extract' do
    subject(:messages) { described_class.extract(row, '銀幣') }

    let(:row) { VALID_ROW }

    it { expect(messages.map { |m| m['role'] }).to eq(%w[system user assistant]) }

    it 'is expected to put the task and turn after the shared sections' do
      expect(messages[0]['content']).to eq(
        "#{shared}# Task\nextract\n# Turn\nitem: 林語豎琴\nprice: 5170\nvars: none\nhistory: none\n" \
        "previous_player: 想問問價錢。\nprevious_npc: 這把要 5170 銀幣。"
      )
    end

    it { expect(messages[1]['content']).to eq('我只有3619銀幣，你能不能算我？') }

    it 'is expected to reply with the labels and the note' do
      expect(JSON.parse(messages[2]['content'])).to eq('intent' => 'offer', 'attitude' => 'plain', 'offer' => 3619,
                                                       'topic' => nil, 'subject' => nil, 'note' => '出價，說只有這麼多')
    end

    context 'when the turn is the first of a negotiation' do
      let(:row) { VALID_ROW.merge('previous_player' => nil, 'previous_npc' => nil) }

      it { expect(messages[0]['content']).to end_with("history: none\nprevious: none") }
    end

    context 'when an inquiry names registered people in a sample with swapped names' do
      subject(:messages) { described_class.extract(inquiry, '銀幣', names: names) }

      it 'is expected to list the swapped names and the history in slots' do
        expect(messages[0]['content']).to include(
          "vars:\n- person1: 藥師阿月\n- place1: 舊港\nhistory:\n- haggle plain 問{item}價格 → counter\n" \
          "- inquire/place plain 問{place1}怎麼走 → talk：{place1}在北門旁\n"
        )
      end

      it { expect(messages[0]['content']).to include('previous_npc: 藥師阿月的手藝不錯。') }
      it { expect(messages[1]['content']).to eq('請問藥師阿月還在舊港嗎？') }

      it 'is expected to reply with the topic, the subject, and a slotted note' do
        expect(JSON.parse(messages[2]['content'])).to include('topic' => 'people', 'subject' => 'person1',
                                                              'note' => '問{person1}在不在{place1}')
      end
    end

    context 'when the line names a registered person by a short form' do
      subject(:messages) { described_class.extract(inquiry.merge('input' => '老吳還在嗎？'), '銀幣', names: names) }

      it { expect(messages[1]['content']).to eq('阿月還在嗎？') }
    end

    context 'when the history keeps only the newest entry' do
      subject(:messages) { described_class.extract(inquiry, '銀幣', history: 1) }

      it { expect(messages[0]['content']).to include("history:\n- inquire/place plain 問{place1}怎麼走") }
      it { expect(messages[0]['content']).not_to include('counter') }
    end

    context 'when the history is cut to nothing' do
      subject(:messages) { described_class.extract(inquiry, '銀幣', history: 0) }

      it { expect(messages[0]['content']).to include('history: none') }
    end
  end

  describe '.render' do
    subject(:messages) { described_class.render(row, '銀幣') }

    let(:row) { VALID_ROW }

    it 'is expected to give the game decision as the turn' do
      expect(messages[0]['content']).to eq(
        "#{shared}# Task\nrender\n# Turn\nitem: 林語豎琴\nrelationship: allied\naction: counter\n" \
        "price: 4606\nplayer_offer: 3619\nemotion: neutral\ntopic: none\ninfo: none\nvars: none\nhistory: none"
      )
    end

    it { expect(JSON.parse(messages[2]['content'])).to eq('message' => '差太多了啦，{price} {currency}，這已經很低了。') }

    context 'when the NPC leaves' do
      let(:row) { VALID_ROW.merge('intent' => 'chat', 'offer' => '', 'action' => 'leave', 'action_price' => '') }

      it { expect(messages[0]['content']).to include("action: leave\nprice: none\nplayer_offer: none") }
    end

    context 'when the game tells an inquiry the info it picked' do
      let(:row) { inquiry }

      it { expect(messages[0]['content']).to include("topic: people\ninfo: {person1}搬去{place1}了\nvars:\n- person1: 鐵匠老吳") }
      it { expect(JSON.parse(messages[2]['content'])).to eq('message' => '{person1}搬去{place1}了喔。') }
    end
  end

  describe '.emotion' do
    subject { described_class.emotion(VALID_ROW.merge('attitude' => attitude, 'action' => action)) }

    let(:action) { 'counter' }

    context 'when the line is polite' do
      let(:attitude) { 'polite' }

      it { is_expected.to eq('pleased') }
    end

    context 'when a plain line gets a counter' do
      let(:attitude) { 'plain' }

      it { is_expected.to eq('neutral') }
    end

    context 'when a plain line reaches a sale' do
      let(:attitude) { 'plain' }
      let(:action) { 'sell' }

      it { is_expected.to eq('pleased') }
    end

    context 'when the NPC leaves a polite player' do
      let(:attitude) { 'polite' }
      let(:action) { 'leave' }

      it { is_expected.to eq('annoyed') }
    end

    context 'when the NPC leaves a plain player' do
      let(:attitude) { 'plain' }
      let(:action) { 'leave' }

      it { is_expected.to eq('annoyed') }
    end

    context 'when the NPC leaves a severely rude player' do
      let(:attitude) { 'severe' }
      let(:action) { 'leave' }

      it { is_expected.to eq('angry') }
    end

    context 'when the line is mildly rude' do
      let(:attitude) { 'mild' }

      it { is_expected.to eq('annoyed') }
    end

    context 'when the line is severely rude, even on a sale' do
      let(:attitude) { 'severe' }
      let(:action) { 'sell' }

      it { is_expected.to eq('angry') }
    end
  end
end
