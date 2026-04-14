# frozen_string_literal: true

module Legion
  module Extensions
    module Assessor
      module Helpers
        module ConfigTemplates
          extend self

          TEMPLATES = {
            trivial_fix:         {
              planning:       { enabled: false, solvers: 1, validators: 0, max_iterations: 1 },
              implementation: { solvers: 1, validators: 0, max_iterations: 1, models: nil },
              validation:     { enabled: false, run_tests: true, run_lint: true, security_scan: false, adversarial_review: false, reviewer_models: nil },
              feedback:       { drain_enabled: false, max_drain_rounds: 1, summarize_after: 1 }
            },
            simple_bug:          {
              planning:       { enabled: false, solvers: 1, validators: 0, max_iterations: 1 },
              implementation: { solvers: 1, validators: 1, max_iterations: 3, models: nil },
              validation:     { enabled: true, run_tests: true, run_lint: true, security_scan: true, adversarial_review: true, reviewer_models: nil },
              feedback:       { drain_enabled: true, max_drain_rounds: 2, summarize_after: 2 }
            },
            moderate_feature:    {
              planning:       { enabled: true, solvers: 1, validators: 1, max_iterations: 2 },
              implementation: { solvers: 1, validators: 3, max_iterations: 5, models: nil },
              validation:     { enabled: true, run_tests: true, run_lint: true, security_scan: true, adversarial_review: true, reviewer_models: nil },
              feedback:       { drain_enabled: true, max_drain_rounds: 3, summarize_after: 2 }
            },
            complex_feature:     {
              planning:       { enabled: true, solvers: 2, validators: 2, max_iterations: 3 },
              implementation: { solvers: 2, validators: 3, max_iterations: 8, models: nil },
              validation:     { enabled: true, run_tests: true, run_lint: true, security_scan: true, adversarial_review: true, reviewer_models: nil },
              feedback:       { drain_enabled: true, max_drain_rounds: 3, summarize_after: 2 }
            },
            critical_production: {
              planning:       { enabled: false, solvers: 1, validators: 0, max_iterations: 1 },
              implementation: { solvers: 3, validators: 3, max_iterations: 10, models: nil },
              validation:     { enabled: true, run_tests: true, run_lint: true, security_scan: true, adversarial_review: true, reviewer_models: nil },
              feedback:       { drain_enabled: true, max_drain_rounds: 3, summarize_after: 2 }
            },
            background:          {
              planning:       { enabled: false, solvers: 1, validators: 0, max_iterations: 1 },
              implementation: { solvers: 1, validators: 0, max_iterations: 2, models: nil },
              validation:     { enabled: false, run_tests: true, run_lint: true, security_scan: false, adversarial_review: false, reviewer_models: nil },
              feedback:       { drain_enabled: false, max_drain_rounds: 1, summarize_after: 1 }
            }
          }.freeze

          DEFAULT_TEMPLATE = :moderate_feature

          def for_classification(complexity:)
            key = complexity.to_sym
            template = TEMPLATES.fetch(key) { TEMPLATES[DEFAULT_TEMPLATE] }
            deep_dup(template)
          end

          def merge_with_overrides(template:, overrides:)
            return template if overrides.nil? || overrides.empty?

            deep_merge(template, overrides)
          end

          private

          def deep_dup(hash)
            hash.each_with_object({}) do |(k, v), result|
              result[k] = v.is_a?(Hash) ? deep_dup(v) : v
            end
          end

          def deep_merge(base, overlay)
            base.merge(overlay) do |_key, old_val, new_val|
              if old_val.is_a?(Hash) && new_val.is_a?(Hash)
                deep_merge(old_val, new_val)
              else
                new_val
              end
            end
          end
        end
      end
    end
  end
end
