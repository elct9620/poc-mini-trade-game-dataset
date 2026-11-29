# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a dataset for fine-tuning a small on-device model to play a merchant NPC in a trade game, hosted as a Hugging Face Dataset. The model makes two calls per turn: extract reads what the player does, and render phrases the NPC's reply to the action the game chose. The game holds every rule and number; the model never decides what happens.

**Language Requirement**: All text is Traditional Chinese (zh-TW) with Taiwan usage.

The contract for both calls — prompt layout, fields, row columns, currency swap, rebalancing, and the game's duties — is `docs/features/npc-calls.md`. Rows, code, and conversion must follow it.

## Dataset Rows

`train.csv`, `validation.csv`, and `test.csv` hold one bargaining turn per row:

- `id`, `dialogue`, `turn`: row identity and its place in a negotiation; the previous turn and history come from earlier rows
- `item_name`, `relationship` (`hostile`, `neutral`, `friendly`, `allied`), `currency` (the currency word the text uses), `vars` (registered names, `person1=…;place1=…`)
- `price`: extract context
- `input`: the player's line
- `intent` (`offer`, `haggle`, `chat`, `threat`, `inquire`), `attitude` (`polite`, `plain`, `mild`, `severe`), `offer`, `topic` (`self`, `people`, `place`, `news`, `trade`), `subject`, `note`: the extract reply
- `action` (`sell`, `counter`, `leave`, `talk`), `action_price`, `info`: the game's decision given to render
- `recall`: `extract` or `render` when that call's answer depends on a turn older than the previous one; its history is never cut
- `message`: the render reply

Emotion is not stored; conversion maps attitude to emotion by the table in the contract. Text keeps literal values and names; conversion turns them into slots.

## Architecture

```
|- bin/
    |- validate              # Check rows against the row rules
    |- convert               # Write extract and render samples as JSONL
    |- evaluate              # Tool: score a served model on a split
|- lib/
    |- dataset.rb            # CSV loader
    |- validation.rb         # Validation use case
    |- validator.rb          # The validator set
    |- validator/            # Row validators
    |- conversion.rb         # Conversion use case
    |- npc_prompt.rb         # Messages of the extract and render calls
    |- npc_schema.rb         # Reply schemas of both calls, built per turn
    |- slots.rb              # Values and names into the slots the model writes
    |- variables.rb          # A row's registered people and places
    |- names.rb              # Train and test name pools
    |- currency.rb           # Train and test currencies
    |- rebalancing.rb        # Cell caps and copies for training
    |- evaluation/           # Model evaluation tool (not part of the dataset)
|- spec/                     # RSpec tests mirror lib/
|- docs/features/            # Dataset features with acceptance criteria
|- docs/tools/               # Tools for using the dataset (model evaluation)
|- docs/rubrics/             # Code review criteria
```

**Design Pattern:**
- **Dataset** (`lib/dataset.rb`): Loads and parses CSV files
- **Validators** (`lib/validator/*.rb`): Each inherits from `BaseValidator` and implements `validate(row)`, raising `ValidationError` with a descriptive message or returning `true`
- **Use cases** (`lib/validation.rb`, `lib/conversion.rb`): Take their dependencies (dataset, validators, IO) through the constructor

**Principles:**
- Dependency injection for loose coupling
- Single responsibility per validator class
- Simple data structures (arrays, hashes)
- Early failure with descriptive error messages

## Development Commands

```bash
# Install dependencies
bundle install

# Run all tests with coverage (reports in coverage/)
bundle exec rspec

# Validate a split; exit code 0 = valid, 1 = errors with row numbers
bundle exec ruby bin/validate train.csv

# Convert a split: train rebalances with train currencies; validation and test use --split test
bundle exec ruby bin/convert train.csv --split train -o train.jsonl
bundle exec ruby bin/convert test.csv --split test -o test.jsonl

# Score a model served on an OpenAI-compatible endpoint (llama-server); see docs/tools/evaluation.md
bundle exec ruby bin/evaluate test.csv --endpoint http://127.0.0.1:8080/v1 --json-schema --no-cache-prompt
```

Dataset features define and check the data. Tools help use it, such as scoring a fine-tuned model; they reuse the contract but add no requirements to the data.
