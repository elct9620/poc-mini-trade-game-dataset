# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/validator/turn_validator'

RSpec.describe Validator::TurnValidator do
  describe '#validate' do
    subject(:validate) { described_class.new.validate(row) }

    context 'when a later turn has its previous turn' do
      let(:row) { VALID_ROW }

      it { is_expected.to be(true) }
    end

    context 'when a first turn has no previous turn' do
      let(:row) { VALID_ROW.merge('turn' => '1', 'previous_player' => nil, 'previous_npc' => nil) }

      it { is_expected.to be(true) }
    end

    context 'when a later turn has no previous turn' do
      let(:row) { VALID_ROW.merge('turn' => '3', 'previous_player' => nil, 'previous_npc' => nil) }

      it { expect { validate }.to raise_error(ValidationError, 'Turn 3 does not follow turn 2') }
    end
  end
end
