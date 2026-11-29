# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/validator/column_validator'

RSpec.describe Validator::ColumnValidator do
  describe '#validate' do
    subject(:validate) { described_class.new.validate(row) }

    context 'when every column is well formed' do
      let(:row) { VALID_ROW }

      it { is_expected.to be(true) }
    end

    context 'when optional numbers are empty' do
      let(:row) { VALID_ROW.merge('offer' => '', 'action_price' => '') }

      it { is_expected.to be(true) }
    end

    context 'when a required column is empty' do
      let(:row) { VALID_ROW.merge('message' => ' ') }

      it { expect { validate }.to raise_error(ValidationError, "Missing 'message'") }
    end

    context 'when a number column is not a positive integer' do
      let(:row) { VALID_ROW.merge('offer' => '0') }

      it { expect { validate }.to raise_error(ValidationError, "'offer' must be a positive integer") }
    end

    context 'when the turn is not a positive integer' do
      let(:row) { VALID_ROW.merge('turn' => 'two') }

      it { expect { validate }.to raise_error(ValidationError, "'turn' must be a positive integer") }
    end
  end
end
