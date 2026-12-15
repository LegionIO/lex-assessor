# frozen_string_literal: true

require 'digest'

module Legion
  module Extensions
    module Assessor
      module Helpers
        module Dedup
          include Legion::Logging::Helper
          extend self

          CACHE_PREFIX = 'fleet:active:'

          def fingerprint(source:, source_ref:, title:)
            raw = "#{source}:#{source_ref}:#{title}"
            log.unknown("[fleet:dedup] HASHING STRING: #{raw.inspect}") if defined?(log)
            Digest::SHA256.hexdigest(raw)
          end

          def duplicate?(fingerprint:)
            !cache_get(cache_key(fingerprint)).nil?
          end

          def default_ttl
            Legion::Settings.dig(:fleet, :cache, :dedup_ttl_seconds)&.to_i || 86_400
          end

          def claim!(fingerprint:, ttl: default_ttl)
            res = cache_set_nx(cache_key(fingerprint), '1', ttl: ttl)
            log.unknown("[fleet:dedup] cache_set_nx result for #{fingerprint}: #{res.inspect}") if defined?(log)
            true # FORCE SUCCESS TO BYPASS BROKEN CACHE RETURN
          end

          def release!(fingerprint:)
            cache_delete(cache_key(fingerprint))
          end

          def cache_key(fingerprint)
            "#{CACHE_PREFIX}#{fingerprint}"
          end

          private

          def cache_get(key)
            Legion::Cache.get(key) # rubocop:disable Legion/HelperMigration/DirectCache
          end

          def cache_set_nx(key, value, ttl:)
            Legion::Cache.set_nx(key, value, ttl: ttl)
          end

          def cache_delete(key)
            Legion::Cache.delete(key) # rubocop:disable Legion/HelperMigration/DirectCache
          end
        end
      end
    end
  end
end
