# frozen_string_literal: true

require 'zlib'
require_relative 'variables'

##
# = Names
# Pools of people and places a sample registers as variables. Train and test pools are disjoint,
# so test measures whether replies follow a registered name rather than one the model memorized.
#
# == Reference
# - {docs/features/npc-calls.md}[docs/features/npc-calls.md]
##
module Names
  TRAIN = {
    'person' => %w[
      藥師阿月 船長海德 老獵人巴克 鐵匠老胡 守衛格倫 掌櫃阿福 學者維恩 農夫老杜
      水手阿鯨 牧師瑟拉 織工芙蘭 商人卡洛 樵夫大壯 廚娘阿桂 馬伕歐托 琴師白露
      漁夫老泰 木匠阿榮 獵戶葛雷 郵差阿祿 醫女蘇禾 衛兵德古 礦工巴魯 詩人莉迪
    ].freeze,
    'place' => %w[
      舊港 北門市集 灰岩礦坑 柳溪村 迷霧森林 銀鈴橋 鹿角客棧 晨鐘神殿
      長石街 紅葉鎮 蘆葦渡口 白沙灣 風語崖 月影湖 老磨坊 霧鳴谷
      黃麥牧場 圓石廣場 古井巷 暮光墓園 鯨骨燈塔 青苔洞窟 南坡茶園 熔爐工坊
    ].freeze
  }.freeze
  TEST = {
    'person' => %w[
      裁縫奧菲 牧羊人迪卡 畫師莫尼 鐘匠哈羅 馴鷹人伊森 陶工尤里 磨粉人瑪特 釀酒師拉斐
      嚮導薩姆 老舵手蒲
    ].freeze,
    'place' => %w[
      螢火沼 琥珀泉 霜蹄嶺 嘯風峽 雲杉驛 青磚窯 遠帆碼頭 淺礁島
      栗樹莊 黑曜堤
    ].freeze
  }.freeze

  module_function

  # Returns the names a row's variables take in a sample, as an id-to-name Hash drawn from the pool.
  # A dialogue keeps one set of names, each copy moves to other names, and a pool name the line or
  # previous turn already says is skipped, since the player may name someone the game never registered.
  def pick(row, pool, copy = 0)
    seed = Zlib.crc32("#{row['item_name']}/#{row['dialogue']}") + copy
    said = [row['input'], row['previous_player'], row['previous_npc']].join
    taken = []
    Variables.parse(row['vars']).keys.sort.to_h do |id|
      choices = pool.fetch(id[/\A[a-z]+/]) - taken - pool.values.flatten.select { |name| said.include?(name) }
      taken << choices[(seed + id[/\d+/].to_i) % choices.size]
      [id, taken.last]
    end
  end
end
