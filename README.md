---
language:
- zh
language_bcp47:
- zh-TW
task_categories:
- text-generation
tags:
- game
- trading
- npc-behavior
- json-output
- synthetic
- conversational
pretty_name: Mini Trade Game NPC Dataset
size_categories:
- 1K<n<10K
license: apache-2.0
configs:
- config_name: default
  data_files:
  - split: train
    path: train.csv
  - split: validation
    path: validation.csv
  - split: test
    path: test.csv
---

# Mini Trade Game NPC Dataset

Negotiation turns in Traditional Chinese (zh-TW) for fine-tuning a small model to play a merchant NPC. The model only reads the player and phrases replies; the game keeps every rule, number, and fact.

| Call    | Model reads                                   | Model writes                                       |
|---------|-----------------------------------------------|----------------------------------------------------|
| Extract | Player line, turn context, names, history     | Intent, attitude, offer, topic, subject, note      |
| Render  | Player line, the game's result and info       | The NPC's message, with slots for the game's values |

The prompts, fields, and conversion rules are in [NPC Calls](docs/features/npc-calls.md).

## Intended Use

The dataset trains an on-device NPC whose game supplies its terms, such as the currency word. It suits a game that decides actions and prices itself.

| Use                         | Fit                                  |
|-----------------------------|--------------------------------------|
| A merchant NPC in a game    | Yes                                  |
| Other NPC roles             | No, the rows cover a merchant only   |
| Languages other than zh-TW  | No                                   |
| Real trading or commerce    | No                                   |

## Data Fields

Each row is one turn of a negotiation; the previous turn and the history come from earlier rows of the same dialogue. Prompt fields copy these columns, and conversion swaps the currency word and registered names.

| Column                              | Holds                                                   |
|-------------------------------------|---------------------------------------------------------|
| `id`, `dialogue`, `turn`            | Row identity and its place in a negotiation             |
| `item_name`                         | The item                                                |
| `relationship`                      | `hostile`, `neutral`, `friendly`, `allied`              |
| `currency`                          | The currency word in the row's text                     |
| `vars`                              | Registered people and places, `person1=…;place1=…`      |
| `price`                             | The NPC's price before the turn                         |
| `input`                             | The player's line                                       |
| `intent`, `attitude`, `offer`       | What the player does                                    |
| `topic`, `subject`, `note`          | What an inquiry asks about, and a short note for history |
| `action`, `action_price`, `info`    | What the game decided and the info it gives             |
| `recall`                            | The call that depends on a turn older than the previous |
| `message`                           | The NPC's reply                                         |

## Data Splits

Validation and test use currencies that never appear in training, so they measure whether replies follow an unseen currency. The splits aim at 80/10/10 of the rows: validation is the eval set during training and selects the checkpoint, test scores the chosen one once. Their names and currencies are held out, so a row never moves between splits; a split is resized by sampling whole dialogues within it.

| Split      | Rows | Use                            |
|------------|------|--------------------------------|
| train      | 3232 | Fine-tuning                    |
| validation | 405  | Eval set, checkpoint selection |
| test       | 405  | Final scoring                  |

Items never repeat across splits.

## Usage

Convert each split into chat-format JSONL. Train is rebalanced per call; validation and test keep every row once.

```bash
bundle exec ruby bin/validate train.csv
bundle exec ruby bin/convert train.csv --split train -o train.jsonl
bundle exec ruby bin/convert test.csv --split test -o test.jsonl
```

[Evaluation](docs/tools/evaluation.md) scores a served model on a split with both calls.

## Data Creation

Labels came first and text second. A script fixed each turn's labels and the game's decision, then Claude Sonnet wrote the player line and the reply to match. The replies were then revised for Taiwan speech against a native speaker's judgements.

| Step     | Source                                                   |
|----------|----------------------------------------------------------|
| Labels   | Simulated negotiations                                   |
| Text     | Claude Sonnet, labels checked blind by Claude Haiku      |
| Revision | Native-speaker rules, judged rewrites, verified wording  |
| Check    | `bin/validate`                                           |

Revised replies keep to forms Taiwan speech uses (價格 over 價錢, 算你 over 給你, classifiers after 這, a space between Chinese and numbers), use particles such as 喔 and 啦 in at most a tenth of a relationship's replies, and add no fact about the item in small talk.

## Limitations

The text is synthetic and written by one model. Real players differ in measurable ways.

| Limitation       | Evidence                                    |
|------------------|---------------------------------------------|
| Long lines       | Median 12 characters; few offers are short  |
| Offers with units | Most offers write a currency word          |
| One NPC voice    | Every reply is the same merchant with fixed speaking habits |
| Fantasy items    | Item names and small talk are fantasy       |

## Contact

Open an issue in the [GitHub repository](https://github.com/elct9620/poc-mini-trade-game-dataset/issues).
