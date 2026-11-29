# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'socket'
require_relative '../../../lib/evaluation/inference_client'

RSpec.describe Evaluation::InferenceClient do
  # Serves one HTTP response and records the request body, standing in for the model server.
  let(:server) { TCPServer.new('127.0.0.1', 0) }
  let(:endpoint) { "http://127.0.0.1:#{server.addr[1]}/v1" }
  let(:requests) { [] }
  let!(:thread) do
    # Resolve lets before the thread starts; RSpec memoization locks across threads.
    status = self.status
    body = self.body
    requests = self.requests
    Thread.new do
      socket = server.accept
      length = 0
      while (line = socket.gets) != "\r\n"
        length = line.split(':').last.to_i if line.downcase.start_with?('content-length')
      end
      requests << JSON.parse(socket.read(length))
      socket.write("HTTP/1.1 #{status}\r\nContent-Type: application/json\r\nContent-Length: #{body.bytesize}\r\n" \
                   "Connection: close\r\n\r\n#{body}")
      socket.close
    end
  end
  let(:status) { '200 OK' }
  let(:body) { JSON.generate({ 'choices' => [{ 'message' => { 'content' => '{"action":"talk"}' } }] }) }
  let(:messages) { [{ 'role' => 'user', 'content' => '你好' }] }

  after do
    thread.join(1)
    server.close
  end

  describe '#complete' do
    context 'when the server returns a completion' do
      subject { described_class.new(endpoint).complete(messages) }

      it { is_expected.to eq('{"action":"talk"}') }
    end

    context 'when the JSON schema is on and a call gives its schema' do
      subject(:client) { described_class.new(endpoint, json_schema: true) }

      it 'is expected to send the schema as the response format with greedy decoding' do
        client.complete(messages, schema: { 'type' => 'object' }, name: 'extract')
        thread.join(1)
        expect(requests.first).to include(
          'response_format' => { 'type' => 'json_schema', 'json_schema' => { 'name' => 'extract', 'schema' => { 'type' => 'object' } } },
          'temperature' => 0
        )
      end
    end

    context 'when the JSON schema is off' do
      subject(:client) { described_class.new(endpoint) }

      it 'is expected to send no response format' do
        client.complete(messages, schema: { 'type' => 'object' })
        thread.join(1)
        expect(requests.first).not_to have_key('response_format')
      end
    end

    context 'when the prompt cache is turned off' do
      subject(:client) { described_class.new(endpoint, cache_prompt: false) }

      it 'is expected to ask the server not to reuse it' do
        client.complete(messages)
        thread.join(1)
        expect(requests.first).to include('cache_prompt' => false)
      end
    end

    context 'when the prompt cache is left on' do
      subject(:client) { described_class.new(endpoint) }

      it 'is expected to leave the server default' do
        client.complete(messages)
        thread.join(1)
        expect(requests.first).not_to have_key('cache_prompt')
      end
    end

    context 'when the server returns an error' do
      subject(:complete) { described_class.new(endpoint).complete(messages) }

      let(:status) { '500 Internal Server Error' }
      let(:body) { '{"error":"boom"}' }

      it { expect { complete }.to raise_error(Evaluation::InferenceClient::Error, /HTTP 500/) }
    end
  end
end
