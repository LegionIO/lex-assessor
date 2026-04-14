# frozen_string_literal: true

require 'bundler/setup'

# Stub Legion::Cache BEFORE requiring anything
module Legion
  module Cache
    @store = {}.freeze
    @mutex = Mutex.new

    def self.store = @mutex.synchronize { @store }

    def self.get(key) = @mutex.synchronize { @store[key] }
    def self.set(key, value, **) = @mutex.synchronize { @store = @store.merge(key => value) }

    def self.set_nx(key, value, ttl: 3600) # rubocop:disable Lint/UnusedMethodArgument
      @mutex.synchronize do
        return false if @store.key?(key)

        @store = @store.merge(key => value)
        true
      end
    end

    def self.delete(key) = @mutex.synchronize { @store = @store.reject { |k, _| k == key } }
    def self.reset! = @mutex.synchronize { @store = {}.freeze }
    def self.clear = @mutex.synchronize { @store = {}.freeze }
  end
end

require 'legion/logging'
require 'legion/json'
require 'legion/crypt'
require 'legion/data'
require 'legion/settings'
require 'legion/transport'

# Stub Legion::Extensions::Helpers::Lex when running standalone
unless defined?(Legion::Extensions::Helpers::Lex)
  module Legion
    module Extensions
      module Helpers
        module Lex
          def self.included(base)
            base.extend(ClassMethods)
          end

          module ClassMethods; end
        end
      end

      module Core; end
    end
  end
end

# Stub Legion::Extensions::Helpers::Task when running standalone
unless defined?(Legion::Extensions::Helpers::Task)
  module Legion
    module Extensions
      module Helpers
        module Task
          def task_update(*); end
          def generate_task_log(**); end
        end
      end
    end
  end
end

# Stub Legion::LLM::Prompt for testing — mimics Pipeline::Response envelope
PromptFakeResponse = Struct.new(:message)

module Legion
  module LLM
    module Prompt
      def self.extract(_text, **kwargs) # rubocop:disable Lint/UnusedMethodArgument
        content = '{"priority":"medium","complexity":"moderate_feature","work_type":"bug_fix",' \
                  '"language":"ruby","estimated_difficulty":0.5}'
        PromptFakeResponse.new({ role: :assistant, content: content })
      end

      def self.dispatch(_text, **kwargs) # rubocop:disable Lint/UnusedMethodArgument
        { content: 'mock response' }
      end
    end
  end
end

require 'legion/extensions/assessor'

RSpec.configure do |config|
  config.example_status_persistence_file_path = '.rspec_status'
  config.disable_monkey_patching!
  config.expect_with(:rspec) { |c| c.syntax = :expect }

  config.before { Legion::Cache.clear }
end
