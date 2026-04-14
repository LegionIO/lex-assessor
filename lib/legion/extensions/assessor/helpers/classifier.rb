# frozen_string_literal: true

module Legion
  module Extensions
    module Assessor
      module Helpers
        module Classifier
          extend self

          CLASSIFICATION_SCHEMA = {
            type:       :object,
            properties: {
              priority:             { type: :string, enum: %w[low medium high critical] },
              complexity:           {
                type: :string,
                enum: %w[trivial_fix simple_bug moderate_feature complex_feature critical_production background]
              },
              work_type:            { type: :string, enum: %w[bug_fix feature refactor test docs dependency security] },
              language:             { type: :string },
              estimated_difficulty: { type: :number, minimum: 0.0, maximum: 1.0 }
            },
            required:   %w[priority complexity work_type estimated_difficulty]
          }.freeze

          def classify(work_item:)
            prompt = build_prompt(work_item: work_item)
            result = Legion::LLM::Prompt.extract(
              prompt,
              schema:  classification_schema,
              tools:   [],
              intent:  { capability: :moderate },
              caller:  { extension: 'lex-assessor', operation: 'classify' },
              agent:   {
                id:   'fleet:assessor',
                name: 'Fleet Assessor',
                type: :autonomous,
                goal: work_item[:title]
              },
              tracing: {
                trace_id:       work_item[:work_item_id],
                correlation_id: work_item[:source_ref]
              }
            )

            normalize_result(json_parse(result.message[:content]))
          end

          def classification_schema
            CLASSIFICATION_SCHEMA
          end

          def build_prompt(work_item:)
            <<~PROMPT
              Classify this work item for an autonomous coding pipeline.

              Source: #{work_item[:source]}
              Reference: #{work_item[:source_ref]}
              Title: #{work_item[:title]}
              Description: #{work_item[:description]}

              Classify the complexity, priority, work type, primary language, and estimated difficulty (0.0 to 1.0).

              Complexity levels:
              - trivial_fix: one-line change, obvious fix
              - simple_bug: clear bug, single file, straightforward
              - moderate_feature: multi-file change, needs planning
              - complex_feature: architectural change, multiple subsystems
              - critical_production: production outage, needs immediate fix with max capability
              - background: low-priority chore, minimal review needed
            PROMPT
          end

          def difficulty_to_capability(difficulty)
            case difficulty
            when 0.0...0.3 then :basic
            when 0.3...0.6 then :moderate
            else :reasoning
            end
          end

          private

          def json_parse(content)
            Legion::JSON.load(content) # rubocop:disable Legion/HelperMigration/DirectJson
          end

          def normalize_result(result)
            {
              priority:             (result[:priority] || :medium).to_sym,
              complexity:           (result[:complexity] || :moderate_feature).to_sym,
              work_type:            (result[:work_type] || :bug_fix).to_sym,
              language:             (result[:language] || :ruby).to_sym,
              estimated_difficulty: (result[:estimated_difficulty] || 0.5).to_f.clamp(0.0, 1.0)
            }
          end
        end
      end
    end
  end
end
