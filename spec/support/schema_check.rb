# frozen_string_literal: true

# Checks a value against the JSON schema subset NpcSchema uses: anyOf, const, enum, type, pattern, minimum,
# required, and additionalProperties false. The real decoder is the game's; this keeps the shapes honest in specs.
module SchemaCheck
  TYPES = { 'object' => Hash, 'string' => String, 'integer' => Integer, 'null' => NilClass }.freeze

  module_function

  def valid?(schema, value)
    return schema['anyOf'].any? { |option| valid?(option, value) } if schema.key?('anyOf')
    return false if schema.key?('const') && value != schema['const']
    return false if schema.key?('enum') && !schema['enum'].include?(value)
    return false if schema.key?('type') && !value.is_a?(TYPES.fetch(schema['type']))
    return false if schema.key?('pattern') && !Regexp.new(schema['pattern'].sub(/\A\^/, '\A').sub(/\$\z/, '\z')).match?(value)
    return false if schema.key?('minimum') && value < schema['minimum']

    schema['type'] == 'object' ? object?(schema, value) : true
  end

  def object?(schema, value)
    properties = schema.fetch('properties', {})
    return false unless (schema['required'] || []).all? { |key| value.key?(key) }
    return false if schema['additionalProperties'] == false && !(value.keys - properties.keys).empty?

    value.all? { |key, item| !properties.key?(key) || valid?(properties[key], item) }
  end
end
