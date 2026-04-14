# frozen_string_literal: true

RSpec.describe Legion::Extensions::Assessor::Helpers::Dedup do
  before { Legion::Cache.clear }

  describe '.fingerprint' do
    it 'produces a SHA256 hex string' do
      result = described_class.fingerprint(source: 'github', source_ref: 'LegionIO/lex-exec#42',
                                           title: 'Fix sandbox timeout')
      expect(result).to match(/\A[a-f0-9]{64}\z/)
    end

    it 'produces the same fingerprint for the same inputs' do
      fp1 = described_class.fingerprint(source: 'github', source_ref: 'ref', title: 'title')
      fp2 = described_class.fingerprint(source: 'github', source_ref: 'ref', title: 'title')
      expect(fp1).to eq(fp2)
    end

    it 'produces different fingerprints for different inputs' do
      fp1 = described_class.fingerprint(source: 'github', source_ref: 'ref', title: 'title A')
      fp2 = described_class.fingerprint(source: 'github', source_ref: 'ref', title: 'title B')
      expect(fp1).not_to eq(fp2)
    end
  end

  describe '.duplicate?' do
    it 'returns false when no prior entry exists' do
      expect(described_class.duplicate?(fingerprint: 'abc123')).to be false
    end

    it 'returns true when a prior entry exists' do
      described_class.claim!(fingerprint: 'abc123')
      expect(described_class.duplicate?(fingerprint: 'abc123')).to be true
    end
  end

  describe '.claim!' do
    it 'returns true on first claim (set-if-not-exists)' do
      expect(described_class.claim!(fingerprint: 'new_fp')).to be true
    end

    it 'returns false on duplicate claim (atomic SETNX)' do
      described_class.claim!(fingerprint: 'dup_fp')
      expect(described_class.claim!(fingerprint: 'dup_fp')).to be false
    end
  end

  describe '.release!' do
    it 'removes the dedup entry so the fingerprint can be reclaimed' do
      described_class.claim!(fingerprint: 'rel_fp')
      described_class.release!(fingerprint: 'rel_fp')
      expect(described_class.duplicate?(fingerprint: 'rel_fp')).to be false
    end
  end

  describe '.cache_key' do
    it 'prefixes with fleet:active:' do
      expect(described_class.cache_key('abc')).to eq('fleet:active:abc')
    end
  end
end
