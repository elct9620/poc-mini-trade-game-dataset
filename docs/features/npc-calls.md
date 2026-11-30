# NPC Calls

The model plays one NPC through two calls per turn: extract reads the player's line, and render phrases the NPC's reply. The game holds every rule, number, and name between them, so the model never decides what happens.

| Call    | Reads                                  | Writes                          |
|---------|----------------------------------------|---------------------------------|
| Extract | Player line and turn context           | Intent, attitude, offer, topic, subject, note |
| Render  | Player line and the game's turn result | NPC message                     |

## Turn Flow

The game calls extract, resolves the turn with its own rules, then calls render with the result. Resolve is game code, not a model call.

```
Player         Game              Model
  │   line       │                  │
  │─────────────▶│  extract prompt  │
  │              │─────────────────▶│
  │              │◀─────────────────│
  │              │  intent JSON     │
  │              │──┐               │
  │              │  │ resolve       │
  │              │◀─┘               │
  │              │  render prompt   │
  │              │─────────────────▶│
  │              │◀─────────────────│
  │   reply      │  npc line        │
  │◀─────────────│                  │
```

## Prompt Layout

Both system prompts are Markdown sections in a fixed order. The first two sections are identical in both calls, so the game reuses their KV cache.

| Section    | Holds                          | Shared |
|------------|--------------------------------|--------|
| `# World`  | Terms the game uses            | Yes    |
| `# NPC`    | The NPC's identity             | Yes    |
| `# Task`   | `extract` or `render`          | No     |
| `# Turn`   | Fields of that call            | No     |

The task is a fixed label because the calls are a fixed set. Prompts carry no output format; the game constrains each reply with its JSON schema. Sections avoid `< >`, since Gemma reserves angle-bracket tokens such as `<start_of_turn>` and HTML tags.

### Shared Sections

World holds concrete terms only. A genre label such as fantasy does not fix a game's terms, so it is left out.

```
# World
currency: 銀幣
# NPC
role: merchant
```

| Field      | Value                                    |
|------------|------------------------------------------|
| `currency` | The game's currency word                 |
| `role`     | `merchant`, the only NPC the data covers |

A field joins World or NPC only when the training data varies it. A field that never varies is learned as a constant.

## Variables

Every value the game owns reaches a reply as a slot. The model reads the value and writes the slot, and the game writes the value back. A wrong number or a made-up name therefore cannot reach the player.

| Slot                       | Value                   | Registered by           |
|----------------------------|-------------------------|-------------------------|
| `{price}`                  | The turn's `price`      | Always, render only     |
| `{offer}`                  | The turn's `player_offer` | Always, render only   |
| `{currency}`               | World `currency`        | Always, render only     |
| `{item}`                   | The turn's `item`       | Always                  |
| `{person1}`, `{person2}` … | A person's name         | The game, in `vars`     |
| `{place1}`, `{place2}` …   | A place's name          | The game, in `vars`     |

### Variable List

Both calls list the people and places the game has registered for the turn. The list may hold variables the line never mentions, so a match comes from reading, not from a single candidate.

```
vars:
- person1: 鐵匠老吳
- place1: 東街
```

With nothing registered the field is one line, `vars: none`. Ids number each kind from 1; the numbering carries no meaning.

## Turn History

History lists the turns before the previous one, oldest first, one entry per turn. The previous turn stays verbatim in its own fields, so history only carries what is older.

```
history:
- chat plain 問{item}是誰打的 → talk
- inquire/people polite 問{person1}的下落 → talk：{person1}搬去{place1}了
```

| Part       | Value                                        |
|------------|----------------------------------------------|
| Labels     | The turn's intent, `/topic` on inquire, and attitude |
| Note       | The turn's extract `note`                    |
| Result     | The game's action                            |
| Info       | `：` and the info the game gave, when it gave one |

The game decides how many entries to keep and drops the oldest first. With no entry the field is one line, `history: none`. History carries no numbers; earlier offers and prices stay in the game.

## Extract Call

Extract reads the player's line against the negotiation so far. The player's line is the user message.

```
# Task
extract
# Turn
item: 林語豎琴
price: 5170
vars:
- person1: 鐵匠老吳
history: none
previous_player: 聽說你拿到林語豎琴了，想問問價錢。
previous_npc: 你消息真靈通，這把要5170銀幣。
```

| Field             | Value                                         |
|-------------------|-----------------------------------------------|
| `item`            | Item name                                     |
| `price`           | The NPC's current price                       |
| `vars`            | The turn's variable list                      |
| `history`         | The turn history                              |
| `previous_player` | Player line of the previous turn              |
| `previous_npc`    | NPC message of the previous turn, values filled |

On the first turn the two previous fields become one line, `previous: none`.

### Extract Reply

The reply names what the player does, never what the NPC does about it.

```json
{"intent":"inquire","attitude":"polite","offer":null,"topic":"people","subject":"person1","note":"問{person1}的下落"}
```

| Field      | Values                                            |
|------------|---------------------------------------------------|
| `intent`   | `offer`, `haggle`, `chat`, `threat`, `inquire`    |
| `attitude` | `polite`, `plain`, `mild`, `severe`               |
| `offer`    | Price written in the line, else `null`            |
| `topic`    | What an inquiry asks about, else `null`           |
| `subject`  | The variable a people or place inquiry names, else `null` |
| `note`     | What the line says, for later history             |

### Intent Boundary

Inquire asks about anything outside this deal; a question about the item stays chat. The boundary is the deal, not the tone, so the game can answer an inquiry from its own state.

| Intent    | The line                                           |
|-----------|----------------------------------------------------|
| `offer`   | Names a price for the item                         |
| `haggle`  | Asks the price or bargains without naming one      |
| `chat`    | Talks about the item or the deal, greets, thanks, or remarks |

A chat reply reacts with the merchant's opinion or feeling and adds no fact about the item beyond its name and what the player said; facts belong to the game.
| `threat`  | Threatens the NPC or the shop                      |
| `inquire` | Asks about anything outside this deal              |

### Attitude Values

Attitude is one field because politeness and rudeness never occur in the same line. Each value names what the line does.

| Attitude | The line                                                   |
|----------|------------------------------------------------------------|
| `polite` | Greets, thanks, praises, or asks nicely (拜託, 麻煩, 請, 不好意思) |
| `plain`  | Does none of the others                                    |
| `mild`   | Disparages the goods or price, or has a sharp tone         |
| `severe` | Insults, accuses the NPC of cheating, or demands it free   |

Rudeness wins over politeness, so a line that pleads and insults is rude.

### Inquiry Topics

Topic is the subject of the question, so any game can bind each value to its own lookup. Subject is set only for `people` and `place`, and only to a variable in `vars`; a name the list lacks gives `null`.

| Topic    | The line asks about                       | Example              |
|----------|-------------------------------------------|----------------------|
| `self`   | The NPC: background, life, opinion        | 你這店開多久了？     |
| `people` | Another person                            | 那個鐵匠還在城裡嗎？ |
| `place`  | A place or the way there                  | 北邊的礦坑怎麼去？   |
| `news`   | Events and rumors                         | 最近有發生什麼事嗎？ |
| `trade`  | Trade beyond this deal: other goods, prices elsewhere, supply | 下次會進什麼貨？ |

A question naming a person about a place asks about the person: 「鐵匠搬去哪」 is `people`.

### Note Rules

The note says what the player's line does in a few words, without a subject, so the game can keep it as history. It is written in slots and carries no numbers, so it holds no value the game does not own.

| Rule    | Limit                                              |
|---------|----------------------------------------------------|
| Length  | At most 20 characters, a slot counting as one      |
| Slots   | `{item}` and the turn's variables only             |
| Names   | Registered names only, as slots                    |
| Numbers | None, in digits or Chinese numerals                |
| Currency | None; the note never names it                     |

A name the game never registered is written 某個陌生人 or 某個陌生地點, so whatever the player typed never persists through history.

## Render Call

Render phrases the action the game chose. The player's line is the user message.

```
# Task
render
# Turn
item: 林語豎琴
relationship: allied
action: talk
price: none
player_offer: none
emotion: pleased
topic: people
info: {person1}搬去{place1}了
vars:
- person1: 鐵匠老吳
- place1: 東街
history: none
```

| Field          | Value                                          |
|----------------|------------------------------------------------|
| `relationship` | `hostile`, `neutral`, `friendly`, `allied`     |
| `action`       | `sell`, `counter`, `leave`, `talk`             |
| `price`        | Price for `sell` or `counter`, else `none`     |
| `player_offer` | The player's offer, else `none`                |
| `emotion`      | `pleased`, `neutral`, `annoyed`, `angry`       |
| `topic`        | The extract topic, else `none`                 |
| `info`         | What the game tells the player, in slots, else `none` |

`vars` and `history` are the same as in extract. Action is what the NPC does now; emotion is how the player's line made it feel. They are separate, so a polite player can still meet an NPC who leaves.

### Inquiry Replies

On an inquiry the game decides what the NPC tells. Render phrases the given info and adds no fact of its own; with `info: none` the NPC declines or does not know.

| Info    | The reply                                          |
|---------|----------------------------------------------------|
| Given   | Tells the info in the NPC's words, keeping its slots |
| `none`  | Declines, deflects, or says it does not know       |

### Render Reply

The reply is the NPC's line only, with slots where the game writes its values. The model never writes a number, a currency word, or a registered name itself, so none can come out wrong.

```json
{"message":"{person1}啊，上個月就搬去{place1}了。"}
```

A message uses `{price}`, `{offer}`, `{currency}`, `{item}`, and the turn's variables. As Taiwan writing does, a half-width space sets each number apart from Chinese: `算你 {price} {currency}`, never `{price}{currency}` or a space anywhere else.

### Slot Conversion

Dataset text keeps its literal values, and conversion turns them into slots. Every number in a message is the action price or the player's offer, and every currency word follows one.

1. Replace the row's `action_price` digits with `{price}`.
2. Replace the row's `offer` digits with `{offer}`.
3. Replace the row's `currency` with `{currency}`.
4. Replace the row's `item_name` with `{item}`.
5. Replace each name in `vars` with its variable.

When the offer equals the price, as on a sale at the player's offer, the number becomes `{price}`. The spaces beside a number stay beside its slot. Steps 4 and 5 apply to messages, notes, and info; previous turns and the player's line keep their names.

## Reply Schemas

The game sends each call's JSON schema as `response_format`, so decoding cannot leave the shape. `lib/npc_schema.rb` builds both for a turn, and the game and evaluation use the same builder.

| Field     | Schema                                          |
|-----------|-------------------------------------------------|
| Labels    | Enums of their values; `topic` may be null      |
| `offer`   | A positive integer or null                      |
| `subject` | One of the turn's variables, or null            |
| `note`    | Text with `{item}` and the turn's variables     |
| `message` | Text with the turn's slots; `{price}` only on sell or counter, `{offer}` only after an offer |

All fields are required. Text holds CJK ideographs, full-width punctuation `，。、！？：；「」『』（）…—～`, and the turn's slots; digits are left out, so a number can only come from a slot. A half-width space may stand only beside `{price}` or `{offer}`.

The pattern blocks the foreign-script and Latin fragments a small model drifts into. It cannot block simplified characters, which share the CJK range, nor a name written out instead of its slot.

## Dataset Rows

A row of `train.csv`, `validation.csv`, or `test.csv` is one bargaining turn. Rows of one negotiation share a `dialogue` and count up by `turn`; the previous turn and history come from the earlier rows.

| Column            | Feeds                                  |
|-------------------|----------------------------------------|
| `id`              | Row identity                           |
| `dialogue`, `turn`| Previous turn and history              |
| `item_name`       | Both calls' `item`                     |
| `relationship`    | Render `relationship`                  |
| `currency`        | The currency word the text uses        |
| `vars`            | Both calls' `vars`                     |
| `price`           | Extract `price`                        |
| `input`           | Both calls' user message               |
| `intent`, `attitude`, `offer`, `topic`, `subject`, `note` | Extract reply; `offer` and `topic` also feed render |
| `action`          | Render `action`                        |
| `action_price`    | Render `price`                         |
| `info`            | Render `info`                          |
| `recall`          | The call whose reply depends on history |
| `message`         | Render reply                           |

`vars` lists `id=name` pairs separated by `;`, such as `person1=鐵匠老吳;place1=東街`. Emotion is not stored; the emotion table derives it.

### Row Validation

`bin/validate` checks each row and prints one message per failure with the row number.

| Message                                             | Raised when                        |
|-----------------------------------------------------|------------------------------------|
| `Missing '{column}'`                                | A required column is empty         |
| `Invalid {column} '{value}'`                        | A label outside its values         |
| `'{column}' must be a positive integer`             | A number column is malformed       |
| `'offer' must be set only for intent 'offer'`       | Offer and intent disagree          |
| `'topic' must be set only for intent 'inquire'`     | Topic and intent disagree          |
| `'subject' must be set only for topic people or place` | Subject and topic disagree      |
| `Unknown variable '{id}'`                           | A subject or slot not in `vars`    |
| `'action_price' must be set only for sell or counter` | Price and action disagree        |
| `'info' must be set only for intent 'inquire'`      | Info on another intent             |
| `Threat must have attitude 'severe'`                | A threat with another attitude     |
| `Message number {n} is neither the price nor the offer` | A number no slot can hold      |
| `Message number {n} needs a space beside Chinese`   | A number touching a Chinese character |
| `Message has a space away from a number`            | A space not between a number and Chinese |
| `Note must not hold numbers`                        | A digit or Chinese numeral in a note |
| `Note must not name the currency`                   | The row's currency in a note       |
| `Note must be at most 20 characters`                | A note over the length limit       |
| `Turn {n} does not follow turn {n-1}`               | A gap in a dialogue's turns        |
| `Recall needs a turn before the previous one`       | A recall row before turn 3         |

Required columns are all but `vars`, `offer`, `topic`, `subject`, `action_price`, `info`, and `recall`.

### Emotion Table

Emotion follows the attitude, with two exceptions. A plain line that reaches a sale pleases the NPC, and an NPC that leaves without anger has run out of patience.

| Attitude         | Emotion                                  |
|------------------|------------------------------------------|
| `polite`         | `pleased`, or `annoyed` on `leave`       |
| `plain`          | `neutral`; `pleased` on `sell`; `annoyed` on `leave` |
| `mild`           | `annoyed`                                |
| `severe`, threat | `angry`                                  |

## Value Swap

Conversion swaps the currency and every registered name for one drawn from the split's pool, consistently across a dialogue. Test pools never appear in training, so test measures whether the model reads slots rather than memorizing values.

| Split | Currencies                       | Names                    |
|-------|----------------------------------|--------------------------|
| Train | 金幣 銀幣 銅幣 晶石 貝殼         | Train pool of each kind  |
| Train | 靈石 銀兩 代幣 寶石 點數         |                          |
| Test  | 信用點 星幣 能量幣                | Test pool of each kind   |

Every occurrence of the row's currency or a registered name in its line and previous turn becomes the swapped value; replies write slots instead. A person named by the last two characters of the name, as 老泰 for 漁夫老泰, takes the swapped name's last two characters; places swap only in full. Validation uses the test pools too, so checkpoint selection rewards the same skill.

## History Sampling

A training sample keeps a random number of its history entries, from none to all, dropping the oldest first. The model therefore meets every length and a truncated history, whatever limit a game picks.

| Row                | Train                          | Validation, test |
|--------------------|--------------------------------|------------------|
| `recall` empty     | Random, 0 to 8, oldest dropped | All, up to 8     |
| `recall` set       | All, up to 8                   | All, up to 8     |

A recall row's label or reply depends on a turn older than the previous one, so cutting its history would teach a guess. Its turn therefore stays in every sample, and evaluation can drop it on purpose to see whether the reply changes.

| `recall`  | Depends on history                      |
|-----------|-----------------------------------------|
| `extract` | The extract labels, such as `subject`   |
| `render`  | The reply, such as recalling a reason   |

## Rebalancing

Each call's training samples are rebalanced by cell: intent × attitude for extract, action × emotion for render. Validation and test are not rebalanced.

| Rule  | Behaviour                                                  |
|-------|------------------------------------------------------------|
| Cap   | A cell keeps at most 15% of the call's rebalanced samples  |
| Floor | A cell under a quarter of the mean cell is copied          |
| Copy  | At most 3 copies, each with the next train values          |
| Keep  | A capped cell keeps rows with rare features first          |
| Topic | No topic exceeds 30% of the inquire samples                |

Rare features are a line of at most 6 characters, an offer without a unit, a first-turn offer, and a Hostile NPC.

## Game Duties

The contract holds only if the game does its part. Each duty keeps a decision out of the model.

| Duty                 | Rule                                            |
|----------------------|-------------------------------------------------|
| Offer check          | The world's currency counts as a coin unit      |
| Resolve              | Action and price come from the game's rules     |
| Emotion              | The game maps attitude to emotion by the table  |
| Friendship           | The game computes it from attitude and offer    |
| Variables            | The game registers names and keeps their ids stable in a dialogue |
| Info                 | The game picks info by topic, subject, and its state |
| History              | The game builds entries and picks how many to keep |
| Schemas              | The game builds each call's schema from the turn's variables, price, and offer |
| Slots                | The game writes every slot before showing a line |

## Conversion

`bin/convert` writes chat-format JSONL, one sample per line. The split decides the swap pools, history sampling, and rebalancing.

```bash
bundle exec ruby bin/convert train.csv --split train -o train.jsonl
bundle exec ruby bin/convert test.csv --split test -o test.jsonl
```

| `--split`  | Pools | History | Rebalanced |
|------------|-------|---------|------------|
| `train`    | Train | Sampled | Yes        |
| `test`     | Test  | All     | No         |

Convert `validation.csv` with `--split test`.

## Acceptance Criteria

The feature is complete when these hold:

1. `bin/validate` passes every row of the three splits.
2. Each validation failure prints its message with the row number.
3. A test conversion writes one extract and one render sample per row.
4. Test samples use only test currencies and test names.
5. Every slot in a sample's note, info, or message is registered for its turn.
6. Training samples cover history lengths 0 through 8.
7. After rebalancing, no cell exceeds 15% of its call and no topic 30% of inquire.
8. No two training samples are identical.
