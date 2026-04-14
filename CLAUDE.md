# lex-assessor: Fleet Pipeline Intake

**Level 3 Documentation**
- **Parent**: `CLAUDE.md` (monorepo root)

## Purpose

First stage of the Fleet Pipeline. Receives normalized work items from source absorbers, deduplicates via Redis SETNX, classifies via LLM structured output, applies config templates based on classification, and routes to the next pipeline stage. Also handles escalation when work items exceed max validation iterations.

**Gem**: `lex-assessor`
**Version**: 0.1.0
**Namespace**: `Legion::Extensions::Assessor`

## Runners

### `Runners::Assessor`
- `assess(results: nil, work_item: nil, args: nil, **)` -- Dedup, classify, apply config template, return assessed work item
- `escalate(results: nil, work_item: nil, args: nil, **)` -- Handle max-iteration escalation, clear caches, notify

## Helpers

- `Helpers::ConfigTemplates` -- Preset pipeline configs by classification (trivial_fix through critical_production)
- `Helpers::Dedup` -- SHA256 fingerprint + atomic Redis SETNX dedup with 24h TTL
- `Helpers::Classifier` -- LLM structured classification (priority, complexity, difficulty, work_type)

## Transport

- Exchange: `lex.assessor` (topic, durable)
- Queue: `lex.assessor.runners.assessor` (durable, routing key `lex.assessor.runners.assessor.#`)

## Development

```bash
bundle install
bundle exec rspec
bundle exec rubocop
```
