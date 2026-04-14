# frozen_string_literal: true

RSpec.describe Legion::Extensions::Assessor::Runners::Assessor do
  let(:runner) { Module.new { extend Legion::Extensions::Assessor::Runners::Assessor } }

  let(:work_item) do
    {
      work_item_id: 'uuid-001',
      source:       'github',
      source_ref:   'LegionIO/lex-exec#42',
      source_event: 'issues.opened',
      title:        'Fix sandbox timeout on macOS',
      description:  'The exec sandbox times out after 30s on macOS ARM64',
      repo:         { owner: 'LegionIO', name: 'lex-exec', default_branch: 'main', language: 'ruby' },
      config:       {
        priority:              :medium,
        complexity:            nil,
        estimated_difficulty:  nil,
        planning:              { enabled: true, solvers: 1, validators: 1, max_iterations: 2 },
        implementation:        { solvers: 1, validators: 3, max_iterations: 5, models: nil },
        validation:            { enabled: true, run_tests: true, run_lint: true, security_scan: true, adversarial_review: true },
        feedback:              { drain_enabled: true, max_drain_rounds: 3, summarize_after: 2 },
        workspace:             { isolation: :worktree, cleanup_on_complete: true },
        context:               { load_repo_docs: true, load_file_tree: true, max_context_files: 50 },
        tracing:               { stage_comments: true, token_tracking: true },
        safety:                { poison_message_threshold: 2, cancel_allowed: true },
        selection:             { strategy: :test_winner },
        escalation:            { on_max_iterations: :human, consent_domain: 'fleet.shipping' }
      },
      pipeline: {
        stage:            'intake',
        trace:            [],
        attempt:          0,
        feedback_history: [],
        plan:             nil,
        changes:          nil,
        review_result:    nil,
        pr_number:        nil,
        branch_name:      nil,
        context_ref:      nil
      }
    }
  end

  describe '#assess' do
    it 'returns success with assessed work item' do
      result = runner.assess(work_item: work_item)
      expect(result[:success]).to be true
    end

    it 'sets pipeline stage to assessed' do
      result = runner.assess(work_item: work_item)
      expect(result[:work_item][:pipeline][:stage]).to eq('assessed')
    end

    it 'fills in classification fields' do
      result = runner.assess(work_item: work_item)
      expect(result[:work_item][:config][:complexity]).not_to be_nil
      expect(result[:work_item][:config][:estimated_difficulty]).not_to be_nil
      expect(result[:work_item][:config][:priority]).not_to be_nil
    end

    it 'materializes resolved_max_iterations at top level' do
      result = runner.assess(work_item: work_item)
      expect(result[:work_item][:resolved_max_iterations]).to be_a(Integer)
    end

    it 'adds a trace entry' do
      result = runner.assess(work_item: work_item)
      trace = result[:work_item][:pipeline][:trace]
      expect(trace.size).to eq(1)
      expect(trace.first[:stage]).to eq('assessor')
    end

    it 'returns duplicate when work item already claimed' do
      Legion::Extensions::Assessor::Helpers::Dedup.claim!(
        fingerprint: Legion::Extensions::Assessor::Helpers::Dedup.fingerprint(
          source:     work_item[:source],
          source_ref: work_item[:source_ref],
          title:      work_item[:title]
        )
      )
      result = runner.assess(work_item: work_item)
      expect(result[:success]).to be false
      expect(result[:reason]).to eq(:duplicate)
    end

    it 'claims the dedup fingerprint on success' do
      runner.assess(work_item: work_item)
      fp = Legion::Extensions::Assessor::Helpers::Dedup.fingerprint(
        source:     work_item[:source],
        source_ref: work_item[:source_ref],
        title:      work_item[:title]
      )
      expect(Legion::Extensions::Assessor::Helpers::Dedup.duplicate?(fingerprint: fp)).to be true
    end
  end

  describe '#escalate' do
    let(:escalation_item) do
      work_item.merge(
        pipeline: work_item[:pipeline].merge(
          stage:         'validated',
          attempt:       5,
          review_result: { verdict: 'rejected', issues: ['quality too low'] }
        )
      )
    end

    it 'returns success' do
      result = runner.escalate(work_item: escalation_item)
      expect(result[:success]).to be true
    end

    it 'sets pipeline stage to escalated' do
      result = runner.escalate(work_item: escalation_item)
      expect(result[:work_item][:pipeline][:stage]).to eq('escalated')
    end

    it 'clears the dedup cache' do
      fp = Legion::Extensions::Assessor::Helpers::Dedup.fingerprint(
        source:     escalation_item[:source],
        source_ref: escalation_item[:source_ref],
        title:      escalation_item[:title]
      )
      Legion::Extensions::Assessor::Helpers::Dedup.claim!(fingerprint: fp)
      runner.escalate(work_item: escalation_item)
      expect(Legion::Extensions::Assessor::Helpers::Dedup.duplicate?(fingerprint: fp)).to be false
    end

    it 'clears Redis payload and context refs' do
      Legion::Cache.set("fleet:payload:#{escalation_item[:work_item_id]}", 'data')
      Legion::Cache.set("fleet:context:#{escalation_item[:work_item_id]}", 'data')
      runner.escalate(work_item: escalation_item)
      expect(Legion::Cache.get("fleet:payload:#{escalation_item[:work_item_id]}")).to be_nil
      expect(Legion::Cache.get("fleet:context:#{escalation_item[:work_item_id]}")).to be_nil
    end
  end
end
