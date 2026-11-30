# frozen_string_literal: true

require 'spec_helper'
require 'json'
require_relative '../support/schema_check'
require_relative '../support/rows'
require_relative '../../lib/dataset'
require_relative '../../lib/npc_schema'
require_relative '../../lib/npc_prompt'
require_relative '../../lib/variables'

RSpec.describe NpcSchema do
  let(:rows) { %w[train validation test].flat_map { |split| Dataset.new(File.expand_path("../../#{split}.csv", __dir__)).map(&:to_h) } }
  let(:ids) { ->(row) { Variables.parse(row['vars']).keys } }

  describe '.message_pattern' do
    subject(:pattern) { described_class.message_pattern(%w[person1]) }

    it { is_expected.to match('{person1}說差太多了，{price}{currency}。') }
    it { is_expected.to match('算你 {price} {currency}，{offer} 太低了。') }
    it { is_expected.not_to match('差 太多了，{price} {currency}。') }
    it { is_expected.not_to match('{currency} {item}') }

    context 'when the turn carries no price and no offer' do
      subject(:pattern) { described_class.message_pattern(%w[person1], price: false, offer: false) }

      it { is_expected.to match('{person1}說這個不好說。') }
      it { is_expected.not_to match('一般 {price} {currency}。') }
      it { is_expected.not_to match('你出 {offer} {currency}？') }
    end
    it { is_expected.not_to match('{person2}說差太多了。') }
    it { is_expected.not_to match('差太多了，4606銀幣。') }
    it { is_expected.not_to match('這枚 embl850') }
  end

  describe '.note_pattern' do
    subject(:pattern) { described_class.note_pattern(%w[place1]) }

    it { is_expected.to match('問{place1}怎麼去') }
    it { is_expected.not_to match('出價{offer}') }
  end

  describe '.extract' do
    subject(:schema) { described_class.extract(%w[person1 place1]) }

    let(:reply) { { 'intent' => 'inquire', 'attitude' => 'polite', 'offer' => nil, 'topic' => 'people', 'subject' => 'person1', 'note' => '問{person1}在哪' } }

    it { expect(SchemaCheck.valid?(schema, reply)).to be(true) }
    it { expect(SchemaCheck.valid?(schema, reply.merge('subject' => 'person2'))).to be(false) }
    it { expect(SchemaCheck.valid?(schema, reply.merge('topic' => 'news'))).to be(false) }
    it { expect(SchemaCheck.valid?(schema, reply.merge('intent' => 'chat'))).to be(false) }
    it { expect(SchemaCheck.valid?(schema, reply.merge('intent' => 'threat', 'topic' => nil, 'subject' => nil))).to be(false) }
    it { expect(SchemaCheck.valid?(schema, reply.merge('offer' => 3619))).to be(false) }

    it 'is expected to accept every extract reply of the dataset' do
      rejected = rows.reject { |row| SchemaCheck.valid?(described_class.extract(ids.call(row)), JSON.parse(NpcPrompt.extract(row, '銀幣')[2]['content'])) }
      expect(rejected.map { |row| row['id'] }).to be_empty
    end
  end

  describe '.render' do
    it 'is expected to accept every render reply of the dataset with only its turn\'s number slots' do
      rejected = rows.reject do |row|
        schema = described_class.render(ids.call(row), price: !row['action_price'].to_s.empty?, offer: !row['offer'].to_s.empty?)
        SchemaCheck.valid?(schema, JSON.parse(NpcPrompt.render(row, '銀幣')[2]['content']))
      end
      expect(rejected.map { |row| [row['id'], row['message']] }).to be_empty
    end
  end
end
