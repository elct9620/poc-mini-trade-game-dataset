# frozen_string_literal: true

require 'spec_helper'
require_relative '../../lib/dataset'
require 'tempfile'

RSpec.describe Dataset do
  describe '#each' do
    subject(:rows) { described_class.new(tempfile.path).to_a }

    let(:tempfile) { Tempfile.new(['test', '.csv']) }

    before do
      tempfile.write(csv_content)
      tempfile.rewind
    end

    after do
      tempfile.close
      tempfile.unlink
    end

    context 'when CSV has two turns of one dialogue' do
      let(:csv_content) do
        <<~CSV
          id,dialogue,turn,input,message
          1,1,1,多少錢？,這把要100金幣。
          2,1,2,80金幣可以嗎？,90金幣吧。
        CSV
      end

      it { expect(rows.size).to eq(2) }
      it { expect(rows).to all(be_a(CSV::Row)) }
      it { expect(rows[0].fields('previous_player', 'previous_npc')).to eq([nil, nil]) }
      it { expect(rows[1].fields('previous_player', 'previous_npc')).to eq(['多少錢？', '這把要100金幣。']) }
    end

    context 'when the earlier turn belongs to another dialogue' do
      let(:csv_content) do
        <<~CSV
          id,dialogue,turn,input,message
          1,1,1,多少錢？,這把要100金幣。
          2,2,2,80金幣可以嗎？,90金幣吧。
        CSV
      end

      it { expect(rows[1]['previous_player']).to be_nil }
    end

    context 'when CSV is empty' do
      let(:csv_content) { "id,dialogue,turn,input,message\n" }

      it { is_expected.to be_empty }
    end
  end
end
