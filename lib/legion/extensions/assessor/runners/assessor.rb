# frozen_string_literal: true

module Legion
  module Extensions
    module Assessor
      module Runners
        module Assessor
          # ARCHITECTURE NOTE: This runner is part of the Fleet Pipeline.
          # Routing is handled asynchronously via RMQ based on the pipeline[:stage] transition
          # defined in FLEET_PIPELINE.md. This is a pure function; it does not call the next stage.
          include Legion::Logging::Helper
          extend self

          def assess(results: nil, work_item: nil, args: nil, **)
            results = json_load_string(results) if results.is_a?(String)
            work_item ||= results&.dig(:work_item) || args&.dig(:work_item)
            raise ArgumentError, "work_item is nil in #{__method__}" if work_item.nil?

            log.info "[fleet:assessor] action=assess_start work_item_id=#{work_item[:work_item_id]}"

            fingerprint = Helpers::Dedup.fingerprint(
              source:     work_item[:source],
              source_ref: work_item[:source_ref],
              title:      work_item[:title]
            )

            unless Helpers::Dedup.claim!(fingerprint: fingerprint)
              log.warn "[fleet:assessor] action=dedup_rejected work_item_id=#{work_item[:work_item_id]} reason=duplicate"
              return { success: false, reason: :duplicate, work_item_id: work_item[:work_item_id] }
            end

            log.info "[fleet:assessor] action=dedup_claimed work_item_id=#{work_item[:work_item_id]}"

            classification   = Helpers::Classifier.classify(work_item: work_item)
            template         = Helpers::ConfigTemplates.for_classification(complexity: classification[:complexity])
            source_overrides = extract_source_overrides(work_item[:config])
            merged_config    = Helpers::ConfigTemplates.merge_with_overrides(template: template, overrides: source_overrides)

            log.info "[fleet:assessor] action=classified work_item_id=#{work_item[:work_item_id]} " \
                     "complexity=#{classification[:complexity]} difficulty=#{classification[:estimated_difficulty]}"

            work_item = work_item.merge(
              config:                  work_item[:config].merge(merged_config).merge(
                priority:             classification[:priority],
                complexity:           classification[:complexity],
                estimated_difficulty: classification[:estimated_difficulty]
              ),
              resolved_max_iterations: merged_config.dig(:implementation, :max_iterations) || 5,
              pipeline:                work_item[:pipeline].merge(
                stage: 'assessed',
                trace: work_item[:pipeline][:trace] + [build_trace_entry]
              )
            )

            log.info "[fleet:assessor] action=assess_complete work_item_id=#{work_item[:work_item_id]} stage=assessed"
            { success: true, work_item: work_item }
          end

          def escalate(results: nil, work_item: nil, args: nil, **)
            results = json_load_string(results) if results.is_a?(String)
            work_item ||= results&.dig(:work_item) || args&.dig(:work_item)
            raise ArgumentError, "work_item is nil in #{__method__}" if work_item.nil?

            attempt = work_item.dig(:pipeline, :attempt) || 0
            log.info "[fleet:assessor] action=escalate_start work_item_id=#{work_item[:work_item_id]} attempt=#{attempt}"

            notify_external_systems(work_item)

            # Step 4: Clear dedup cache key
            fingerprint = Helpers::Dedup.fingerprint(
              source:     work_item[:source],
              source_ref: work_item[:source_ref],
              title:      work_item[:title]
            )
            Helpers::Dedup.release!(fingerprint: fingerprint)

            # Step 5: Clear Redis refs (payload, context, worktree)
            cleanup_redis_refs(work_item[:work_item_id])

            # Step 6: Return escalated work item
            work_item = work_item.merge(
              pipeline: work_item[:pipeline].merge(
                stage: 'escalated',
                trace: work_item[:pipeline][:trace] + [build_trace_entry(stage: 'escalation')]
              )
            )

            log.info "[fleet:assessor] action=escalate_complete work_item_id=#{work_item[:work_item_id]} stage=escalated"
            { success: true, work_item: work_item }
          end

          private

          def json_load_string(str)
            Legion::JSON.load(str) # rubocop:disable Legion/HelperMigration/DirectJson
          end

          def extract_source_overrides(config)
            return nil if config.nil?

            overrides = {}
            %i[planning implementation validation feedback workspace context tracing safety selection escalation].each do |key|
              overrides[key] = config[key] if config[key].is_a?(Hash) && !config[key].values.all?(&:nil?)
            end
            overrides.empty? ? nil : overrides
          end

          def build_trace_entry(stage: 'assessor')
            {
              stage:        stage,
              node:         node_name,
              started_at:   ::Time.now.utc.iso8601,
              completed_at: ::Time.now.utc.iso8601,
              token_usage:  nil
            }
          end

          def notify_external_systems(work_item)
            owner        = work_item.dig(:repo, :owner)
            repo         = work_item.dig(:repo, :name)
            issue_number = work_item[:source_ref].to_s.scan(/\d+/).last&.to_i

            if defined?(Legion::Extensions::Github::Runners::Labels)
              Legion::Extensions::Github::Runners::Labels.add_labels_to_issue(
                owner: owner, repo: repo, issue_number: issue_number, labels: ['fleet:escalated']
              )
            else
              Legion::Logging.warn('fleet:assessor: lex-github not loaded; skipping issue label') # rubocop:disable Legion/HelperMigration/DirectLogging
            end

            if defined?(Legion::Extensions::Github::Runners::Comments)
              Legion::Extensions::Github::Runners::Comments.create_issue_comment(
                owner: owner, repo: repo, issue_number: issue_number,
                body:  build_escalation_summary(work_item)
              )
            else
              Legion::Logging.warn('fleet:assessor: lex-github not loaded; skipping escalation comment') # rubocop:disable Legion/HelperMigration/DirectLogging
            end

            submit_to_approval_queue(work_item)
          end

          def submit_to_approval_queue(work_item)
            if defined?(Legion::Extensions::Audit::Runners::ApprovalQueue)
              Legion::Extensions::Audit::Runners::ApprovalQueue.submit(
                approval_type:      'fleet.escalation',
                payload:            { work_item: work_item.merge(pipeline: work_item[:pipeline].merge(attempt: 0, resumed: true)) },
                requester_id:       'fleet:assessor',
                resume_routing_key: 'lex.developer.runners.developer.incorporate_feedback',
                resume_exchange:    'lex.developer'
              )
            else
              Legion::Logging.warn('fleet:assessor: lex-audit not loaded; skipping ApprovalQueue submission') # rubocop:disable Legion/HelperMigration/DirectLogging
            end
          end

          def build_escalation_summary(work_item)
            attempt  = work_item.dig(:pipeline, :attempt) || 0
            review   = work_item.dig(:pipeline, :review_result) || {}
            feedback = Array(work_item.dig(:pipeline, :feedback_history))

            <<~SUMMARY
              ## Fleet Pipeline -- Escalation

              **Work Item**: #{work_item[:work_item_id]}
              **Title**: #{work_item[:title]}
              **Attempts**: #{attempt}
              **Last Verdict**: #{review[:verdict] || 'N/A'}

              ### Feedback History
              #{feedback.map { |f| "- Round #{f[:round]}: #{Array(f[:issues]).join(', ')}" }.join("\n")}

              This work item has been escalated for human review after exceeding the maximum iteration count.
            SUMMARY
          end

          def cleanup_redis_refs(work_item_id)
            cache_delete("fleet:payload:#{work_item_id}")
            cache_delete("fleet:context:#{work_item_id}")
            cache_delete("fleet:worktree:#{work_item_id}")
          end

          def cache_delete(key)
            Legion::Cache.delete(key) # rubocop:disable Legion/HelperMigration/DirectCache
          end

          def node_name
            Legion::Settings.dig(:node, :name) || 'unknown'
          end
        end
      end
    end
  end
end
