# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/validator/spacing_validator'

RSpec.describe Validator::SpacingValidator do
  describe '#validate' do
    subject(:validate) { described_class.new.validate(row) }

    context 'when each number is set apart from Chinese by a space' do
      let(:row) { VALID_ROW.merge('message' => '算你 4606 金幣，不能再少了。') }

      it { is_expected.to be(true) }
    end

    context 'when a number opens the message or meets punctuation' do
      let(:row) { VALID_ROW.merge('message' => '4606 金幣，3619，太低了。') }

      it { is_expected.to be(true) }
    end

    context 'when the message has no number' do
      let(:row) { VALID_ROW.merge('message' => '你這是威脅我嗎？我不賣你了，你走吧。') }

      it { is_expected.to be(true) }
    end

    context 'when a number touches Chinese' do
      let(:row) { VALID_ROW.merge('message' => '差太多了，4606金幣。') }

      it { expect { validate }.to raise_error(ValidationError, 'Message number 4606 needs a space beside Chinese') }
    end

    context 'when a space sits between Chinese characters' do
      let(:row) { VALID_ROW.merge('message' => '差 太多了，4606 金幣。') }

      it { expect { validate }.to raise_error(ValidationError, 'Message has a space away from a number') }
    end

    context 'when a space sits before punctuation' do
      let(:row) { VALID_ROW.merge('message' => '算你 4606 ，不能再少了。') }

      it { expect { validate }.to raise_error(ValidationError, 'Message has a space away from a number') }
    end
  end
end
