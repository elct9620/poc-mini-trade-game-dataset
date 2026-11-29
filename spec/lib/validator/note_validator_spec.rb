# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/rows'
require_relative '../../../lib/validator/note_validator'

RSpec.describe Validator::NoteValidator do
  describe '#validate' do
    subject(:validate) { described_class.new.validate(row) }

    context 'when the note is short and plain' do
      let(:row) { VALID_ROW.merge('note' => '出價，說要送朋友') }

      it { is_expected.to be(true) }
    end

    context 'when the note uses numeral words that are not amounts' do
      let(:row) { VALID_ROW.merge('note' => '要求再便宜一點，十分堅持') }

      it { is_expected.to be(true) }
    end

    context 'when names make the note long but count as one character each' do
      let(:row) do
        VALID_ROW.merge('vars' => 'person1=北境鐵匠公會老吳', 'note' => '問北境鐵匠公會老吳的下落，林語豎琴是否他做的')
      end

      it { is_expected.to be(true) }
    end

    context 'when the note writes a number in digits' do
      let(:row) { VALID_ROW.merge('note' => '出價3619') }

      it { expect { validate }.to raise_error(ValidationError, 'Note must not hold numbers') }
    end

    context 'when the note writes an amount in Chinese numerals' do
      let(:row) { VALID_ROW.merge('note' => '出價三千六百') }

      it { expect { validate }.to raise_error(ValidationError, 'Note must not hold numbers') }
    end

    context 'when the note names the currency' do
      let(:row) { VALID_ROW.merge('note' => '嫌金幣不夠') }

      it { expect { validate }.to raise_error(ValidationError, 'Note must not name the currency') }
    end

    context 'when the note is longer than the limit' do
      let(:row) { VALID_ROW.merge('note' => '說這把豎琴的木頭太舊而且弦也鬆了所以不值這個價') }

      it { expect { validate }.to raise_error(ValidationError, 'Note must be at most 20 characters') }
    end
  end
end
