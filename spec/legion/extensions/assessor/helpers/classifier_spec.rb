# frozen_string_literal: true

RSpec.describe Legion::Extensions::Assessor::Helpers::Classifier do
  describe '.classify' do
    let(:work_item) do
      {
        work_item_id: 'test-uuid',
        source:       'github',
        source_ref:   'LegionIO/lex-exec#42',
        title:        'Fix sandbox timeout on macOS',
        description:  'The exec sandbox times out after 30s on macOS ARM64',
        repo:         { owner: 'LegionIO', name: 'lex-exec', language: 'ruby' }
      }
    end

    it 'returns a classification hash with required keys' do
      result = described_class.classify(work_item: work_item)
      expect(result).to include(:priority, :complexity, :work_type, :language, :estimated_difficulty)
    end

    it 'returns a priority symbol' do
      result = described_class.classify(work_item: work_item)
      expect(%i[low medium high critical]).to include(result[:priority])
    end

    it 'returns an estimated_difficulty between 0.0 and 1.0' do
      result = described_class.classify(work_item: work_item)
      expect(result[:estimated_difficulty]).to be_between(0.0, 1.0)
    end

    it 'returns a complexity symbol' do
      result = described_class.classify(work_item: work_item)
      valid = %i[trivial_fix simple_bug moderate_feature complex_feature critical_production background]
      expect(valid).to include(result[:complexity])
    end
  end

  describe '.classification_schema' do
    it 'returns a hash with type :object' do
      expect(described_class.classification_schema[:type]).to eq(:object)
    end

    it 'includes required properties' do
      schema = described_class.classification_schema
      expect(schema[:required]).to include('priority', 'complexity', 'work_type', 'estimated_difficulty')
    end
  end

  describe '.build_prompt' do
    it 'includes the work item title' do
      work_item = { title: 'Test title', description: 'Test desc', source: 'github', source_ref: 'ref' }
      prompt = described_class.build_prompt(work_item: work_item)
      expect(prompt).to include('Test title')
    end

    it 'includes the description' do
      work_item = { title: 'Title', description: 'Detailed bug description', source: 'github', source_ref: 'ref' }
      prompt = described_class.build_prompt(work_item: work_item)
      expect(prompt).to include('Detailed bug description')
    end
  end

  describe '.difficulty_to_capability' do
    it 'maps low difficulty to :basic' do
      expect(described_class.difficulty_to_capability(0.2)).to eq(:basic)
    end

    it 'maps medium difficulty to :moderate' do
      expect(described_class.difficulty_to_capability(0.5)).to eq(:moderate)
    end

    it 'maps high difficulty to :reasoning' do
      expect(described_class.difficulty_to_capability(0.8)).to eq(:reasoning)
    end
  end
end
