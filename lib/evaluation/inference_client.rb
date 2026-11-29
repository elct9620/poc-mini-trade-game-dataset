# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

class Evaluation
  ##
  # = Evaluation::InferenceClient
  # Requests replies from an OpenAI-compatible chat completions endpoint.
  # Uses greedy decoding so an evaluation run is reproducible.
  #
  # == Reference
  # - {docs/tools/evaluation.md}[docs/tools/evaluation.md]
  ##
  class InferenceClient
    ##
    # Raised when the endpoint does not return a completion.
    ##
    class Error < StandardError; end

    # Creates a new InferenceClient instance.
    #
    # endpoint - Base URL ending with the API version, e.g. http://127.0.0.1:8080/v1
    # json_schema - true sends each call's reply schema as response_format, so decoding cannot leave its shape.
    # cache_prompt - false asks llama-server not to reuse the previous request's cache.
    # max_tokens - Upper bound on generated tokens.
    def initialize(endpoint, json_schema: false, cache_prompt: true, max_tokens: 256)
      @uri = URI.join("#{endpoint.chomp('/')}/", 'chat/completions')
      @json_schema = json_schema
      @cache_prompt = cache_prompt
      @max_tokens = max_tokens
    end

    # Returns the assistant reply content for the messages.
    #
    # schema - The reply's JSON schema, sent when json_schema is on.
    # name - The schema's name.
    def complete(messages, schema: nil, name: 'reply')
      response = Net::HTTP.post(@uri, JSON.generate(body(messages, schema, name)), 'Content-Type' => 'application/json')
      raise Error, "HTTP #{response.code}: #{response.body}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body).dig('choices', 0, 'message', 'content').to_s
    end

    private

    def body(messages, schema, name)
      request = { 'messages' => messages, 'temperature' => 0, 'max_tokens' => @max_tokens }
      if @json_schema && schema
        request['response_format'] = { 'type' => 'json_schema', 'json_schema' => { 'name' => name, 'schema' => schema } }
      end
      request['cache_prompt'] = false unless @cache_prompt
      request
    end
  end
end
