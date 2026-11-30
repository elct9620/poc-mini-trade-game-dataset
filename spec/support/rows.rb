# frozen_string_literal: true

# A valid dataset row as the Dataset yields it: a counter to an offer on a later turn, with its previous turn
# attached. Specs override columns with merge.
VALID_ROW = {
  'id' => '1', 'dialogue' => '1', 'turn' => '2', 'history' => [], 'item_name' => '林語豎琴', 'relationship' => 'allied', 'currency' => '金幣', 'price' => '5170',
  'previous_player' => '想問問價錢。', 'previous_npc' => '這把要 5170 金幣。',
  'input' => '我只有3619金幣，你能不能算我？', 'intent' => 'offer', 'attitude' => 'plain', 'offer' => '3619', 'note' => '出價，說只有這麼多',
  'action' => 'counter', 'action_price' => '4606', 'message' => '差太多了啦，4606 金幣，這已經很低了。'
}.freeze
