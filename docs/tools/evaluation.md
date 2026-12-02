# Evaluation

The evaluation tool scores a served model on a split by making both [NPC calls](../features/npc-calls.md) for every row and comparing each reply with the row. It is a tool for using the dataset and adds no requirement to the data.

| Call    | Reply compared with                          |
|---------|----------------------------------------------|
| Extract | The row's labels and note rules              |
| Render  | The slots the row's reference message holds  |

## Usage

The model must be served on an OpenAI-compatible endpoint.

```bash
bundle exec ruby bin/evaluate test.csv --endpoint http://127.0.0.1:8080/v1 --json-schema --no-cache-prompt --report report.jsonl
```

| Option              | Purpose                                              |
|---------------------|------------------------------------------------------|
| `--endpoint`        | Base URL serving the model                           |
| `--json-schema`     | Send each call's reply schema as `response_format`   |
| `--no-cache-prompt` | Send `cache_prompt: false` to llama-server           |
| `--collision`       | Score only rows where the currency collides with a noun |
| `--report`          | Write each row's replies and checks as JSONL         |
| `--parallel`        | Ask N rows at once; serve with N slots (`-np N`)     |

Prompts use the test currencies and names with full history, as a test conversion does. With `--json-schema` each call sends the schema built for its turn's variables. Replies use greedy decoding so runs repeat. Rows take their history from the split, not from earlier replies, so `--parallel` changes only how fast a run finishes; the report keeps row order.

### Collision Check

A game's currency word can also be an ordinary noun, as 寶石 is. `--collision` measures whether extract still reads the offer when the same word names the item and the unit of the price.

| Rule     | Behaviour                                              |
|----------|--------------------------------------------------------|
| Currency | The item name's last two characters, such as 鎖鏈       |
| Rows     | Only rows whose line or previous turn names that word  |
| Example  | 這鎖鏈1214鎖鏈就好                                      |

Read `offer_match` and `intent_match` from this run. Test has 118 such rows, 53 of them offers.

### Prompt Cache

llama-server reuses the previous request's cache for a shared prefix by default. Numerics then depend on row order, so one changed reply shifts every later row.

| Comparing                       | Cache |
|---------------------------------|-------|
| Two models or two settings      | Off   |
| One model against itself        | Either |

## Metrics

Each row is scored in four steps. A metric counts the rows where its check holds.

1. Send the extract prompt built from the row's turn.
2. Send the render prompt built from the row's game decision.
3. For a recall row, send its call again with `history: none`.
4. Check each reply against the row.

### Extract Metrics

Extract metrics compare the reply's fields with the row's columns. `extract_match` keeps to the three fields the gate has always read, so it stays comparable across contracts.

| Metric           | A row counts when                          |
|------------------|--------------------------------------------|
| `json_valid`     | The reply parses as a JSON object          |
| `intent_match`   | `intent` equals the row's                  |
| `attitude_match` | `attitude` equals the row's                |
| `offer_match`    | `offer` equals the row's, null when empty  |
| `extract_match`  | Intent, attitude, and offer all match      |
| `topic_match`    | `topic` equals the row's, null when empty  |
| `subject_match`  | `subject` equals the row's, null when empty |
| `note_clean`     | The note keeps the note rules              |

### Render Metrics

Render metrics read the reply's message. Two metrics count only the rows they apply to.

| Metric                | Rows                    | A row counts when                            |
|-----------------------|-------------------------|----------------------------------------------|
| `json_valid`          | All                     | The reply parses as a JSON object            |
| `message_clean`       | All                     | The message uses only message characters and slots |
| `message_traditional` | All                     | The message has no simplified character      |
| `currency_foreign`    | All                     | The message writes a currency word instead of the slot |
| `price_said`          | `sell` or `counter`     | The message has the `{price}` slot           |
| `currency_own`        | Reference names a currency | The message has the `{currency}` slot     |
| `name_said`           | Reference names a registered name | The message has a variable slot    |
| `name_foreign`        | All                     | The message writes a registered name instead of its slot |

`currency_foreign` and `name_foreign` are the metrics where lower is better. Known currencies are the train and test lists; the names are those the sample's variables took.

Whether the message carries out the action, such as leaving instead of selling, is read by hand in the report.

### History Use

A recall row is asked twice, with its history and with `history: none`. `history_used` counts, on the call the row's `recall` names, the rows that needed their history.

| `recall`  | A row counts when                                        |
|-----------|----------------------------------------------------------|
| `extract` | Intent, topic, and subject are right with history and wrong without |
| `render`  | The message differs                                      |

An extract row right without history is not counted, so a lucky guess is not taken for reading history. A render change is not yet a correct change, so read the two messages in the report.

### Learning Slices

Each row is tagged with the learning points it exercises, and the summary repeats every metric per slice. An aggregate rate hides a point the model rarely practised, so a slice shows which ability the model fails. A failing slice is a reason to check whether more data helps, by training on a larger and a smaller train set and comparing; a slice sets no row target.

| Slice family | Tags a row by                                        |
|--------------|------------------------------------------------------|
| Labels       | `intent:*`, `attitude:*`, `topic:*`                  |
| Offer        | `offer:digits`, `offer:numerals`, `offer:no-unit`, `offer:first-turn`, `offer:below-price`, `offer:at-price`, `offer:above-price` |
| Subject      | `subject:registered`, `subject:unregistered`, `subject:unnamed` |
| Context      | `history:none`, `history:some`, `history:long`, `line:short`, `recall:*` |
| Render       | `cell:action/emotion`, `relationship:*`, `info:*`, `slot:*` |

A slice's lower bound is only as good as its row count; read a slice with few rows as a hint, not a result.

### Simplified Characters

`lib/evaluation/simplified_characters.tsv` lists simplified-only characters and their Taiwan forms, derived from OpenCC. A game converts the one-to-one entries after decoding.

| Rule              | Reason                                    |
|-------------------|-------------------------------------------|
| No dataset character | A listed character is always an error  |
| No currency character | A currency word never counts as simplified |

## Summary

`bin/evaluate` prints JSON with each metric's rate, its 95% Wilson lower bound, and the rows it counts. A release gate reads the lower bound, so a small sample cannot pass on luck.

```json
{"extract": {"intent_match": {"rate": 0.98, "lower": 0.95, "total": 248}},
 "render": {"price_said": {"rate": 0.99, "lower": 0.96, "total": 172}},
 "latency_mean": 0.41, "latency_p95": 0.6}
```

Latency is the seconds a row took for both calls, a whole turn.

## Release Gate

A model is releasable when its single test run meets every gate by the Wilson lower bound. Gates judge extraction and rendering only, never a game's decisions, so the model stays independent of any one game's rules. Render quality has no automatic measure yet, so it is spot-checked instead.

| Check                          | Gate                                   |
|--------------------------------|----------------------------------------|
| `json_valid`, both calls       | No failure                             |
| `extract_match`                | Lower bound ≥ 0.85                     |
| `price_said`                   | Lower bound ≥ 0.90                     |
| `currency_own`, `currency_foreign` | Reported until a baseline exists   |
| `topic_match`, `subject_match`, `name_foreign`, `history_used` | Reported until a baseline exists |
| Render quality                 | Read 2 reports per action × emotion cell |

## Acceptance Criteria

The tool is complete when these hold:

1. `bin/evaluate` prints the summary with every metric above and latency.
2. A reply that is not a JSON object fails every metric of its call.
3. With `--json-schema`, each call sends the schema `lib/npc_schema.rb` builds for its turn.
4. `price_said` and `currency_own` report their own totals.
5. An unreachable endpoint or a failed response prints an error and exits with code 1.
6. A recall row reports `history_used` on the call it names, and nil on the other.
7. The summary gives every metric per learning slice with the slice's row count.
8. With `--parallel N`, up to N rows are asked at once and results keep row order.
