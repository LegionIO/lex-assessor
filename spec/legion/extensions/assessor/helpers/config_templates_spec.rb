# frozen_string_literal: true

RSpec.describe Legion::Extensions::Assessor::Helpers::ConfigTemplates do
  describe '.for_classification' do
    it 'returns trivial config for trivial_fix classification' do
      result = described_class.for_classification(complexity: :trivial_fix)
      expect(result[:planning][:enabled]).to be false
      expect(result[:implementation][:solvers]).to eq(1)
      expect(result[:implementation][:validators]).to eq(0)
      expect(result[:implementation][:max_iterations]).to eq(1)
    end

    it 'returns simple bug config' do
      result = described_class.for_classification(complexity: :simple_bug)
      expect(result[:planning][:enabled]).to be false
      expect(result[:implementation][:solvers]).to eq(1)
      expect(result[:implementation][:validators]).to eq(1)
      expect(result[:implementation][:max_iterations]).to eq(3)
    end

    it 'returns moderate feature config' do
      result = described_class.for_classification(complexity: :moderate_feature)
      expect(result[:planning][:enabled]).to be true
      expect(result[:planning][:solvers]).to eq(1)
      expect(result[:planning][:validators]).to eq(1)
      expect(result[:planning][:max_iterations]).to eq(2)
      expect(result[:implementation][:solvers]).to eq(1)
      expect(result[:implementation][:validators]).to eq(3)
      expect(result[:implementation][:max_iterations]).to eq(5)
    end

    it 'returns complex feature config' do
      result = described_class.for_classification(complexity: :complex_feature)
      expect(result[:planning][:enabled]).to be true
      expect(result[:planning][:solvers]).to eq(2)
      expect(result[:planning][:validators]).to eq(2)
      expect(result[:planning][:max_iterations]).to eq(3)
      expect(result[:implementation][:solvers]).to eq(2)
      expect(result[:implementation][:validators]).to eq(3)
      expect(result[:implementation][:max_iterations]).to eq(8)
    end

    it 'returns critical production config' do
      result = described_class.for_classification(complexity: :critical_production)
      expect(result[:planning][:enabled]).to be false
      expect(result[:implementation][:solvers]).to eq(3)
      expect(result[:implementation][:validators]).to eq(3)
      expect(result[:implementation][:max_iterations]).to eq(10)
    end

    it 'returns background config for low priority' do
      result = described_class.for_classification(complexity: :background)
      expect(result[:planning][:enabled]).to be false
      expect(result[:implementation][:solvers]).to eq(1)
      expect(result[:implementation][:validators]).to eq(0)
      expect(result[:implementation][:max_iterations]).to eq(2)
    end

    it 'defaults to moderate_feature for unknown complexity' do
      result = described_class.for_classification(complexity: :unknown)
      expect(result[:planning][:enabled]).to be true
      expect(result[:implementation][:max_iterations]).to eq(5)
    end
  end

  describe '.merge_with_overrides' do
    it 'preserves explicit source overrides over template' do
      template = described_class.for_classification(complexity: :trivial_fix)
      overrides = { planning: { enabled: true }, implementation: { solvers: 5 } }
      result = described_class.merge_with_overrides(template: template, overrides: overrides)
      expect(result[:planning][:enabled]).to be true
      expect(result[:implementation][:solvers]).to eq(5)
    end

    it 'returns template unchanged when overrides is nil' do
      template = described_class.for_classification(complexity: :simple_bug)
      result = described_class.merge_with_overrides(template: template, overrides: nil)
      expect(result).to eq(template)
    end

    it 'deep merges nested keys' do
      template = described_class.for_classification(complexity: :moderate_feature)
      overrides = { validation: { security_scan: false } }
      result = described_class.merge_with_overrides(template: template, overrides: overrides)
      expect(result[:validation][:security_scan]).to be false
      expect(result[:validation][:run_tests]).to be true
    end
  end
end
