# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/validator/inquiry_validator'

RSpec.describe Validator::InquiryValidator do
  describe '#validate' do
    subject(:validate) { described_class.new.validate(row) }

    let(:inquiry) do
      VALID_ROW.merge('intent' => 'inquire', 'offer' => '', 'topic' => 'people', 'subject' => 'person1',
                      'vars' => 'person1=鐵匠;place1=東街', 'info' => '鐵匠搬去東街了',
                      'action' => 'talk', 'action_price' => '')
    end

    context 'when a bargaining turn leaves the inquiry fields empty' do
      let(:row) { VALID_ROW }

      it { is_expected.to be(true) }
    end

    context 'when an inquiry names a registered person' do
      let(:row) { inquiry }

      it { is_expected.to be(true) }
    end

    context 'when an inquiry gets no info' do
      let(:row) { inquiry.merge('topic' => 'self', 'subject' => '', 'info' => '') }

      it { is_expected.to be(true) }
    end

    context 'when an inquiry has no topic' do
      let(:row) { inquiry.merge('topic' => '', 'subject' => '') }

      it { expect { validate }.to raise_error(ValidationError, "'topic' must be set only for intent 'inquire'") }
    end

    context 'when another intent has a topic' do
      let(:row) { VALID_ROW.merge('topic' => 'news') }

      it { expect { validate }.to raise_error(ValidationError, "'topic' must be set only for intent 'inquire'") }
    end

    context 'when the topic is unknown' do
      let(:row) { inquiry.merge('topic' => 'weather', 'subject' => '') }

      it { expect { validate }.to raise_error(ValidationError, "Invalid topic 'weather'") }
    end

    context 'when another intent has info' do
      let(:row) { VALID_ROW.merge('info' => '鐵匠搬去東街了') }

      it { expect { validate }.to raise_error(ValidationError, "'info' must be set only for intent 'inquire'") }
    end

    context 'when a topic without a named subject has one' do
      let(:row) { inquiry.merge('topic' => 'news') }

      it { expect { validate }.to raise_error(ValidationError, "'subject' must be set only for topic people or place") }
    end

    context 'when the subject is not registered' do
      let(:row) { inquiry.merge('subject' => 'person2') }

      it { expect { validate }.to raise_error(ValidationError, "Unknown variable 'person2'") }
    end

    context 'when vars is malformed' do
      let(:row) { VALID_ROW.merge('vars' => 'person1') }

      it { expect { validate }.to raise_error(ValidationError, "Invalid vars 'person1'") }
    end
  end
end
