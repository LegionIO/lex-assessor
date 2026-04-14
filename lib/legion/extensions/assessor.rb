# frozen_string_literal: true

require_relative 'assessor/version'
require_relative 'assessor/helpers/config_templates'
require_relative 'assessor/helpers/dedup'
require_relative 'assessor/helpers/classifier'
require_relative 'assessor/runners/assessor'

if defined?(Legion::Transport::Exchange)
  require_relative 'assessor/transport/exchanges/assessor'
  require_relative 'assessor/transport/queues/assessor'
end

require_relative 'assessor/actors/assessor'

module Legion
  module Extensions
    module Assessor
      extend Legion::Extensions::Core if defined?(Legion::Extensions::Core)

      def self.llm_required?
        true
      end
    end
  end
end
