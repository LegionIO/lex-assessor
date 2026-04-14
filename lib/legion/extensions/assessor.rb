# frozen_string_literal: true

require 'legion/extensions/assessor/version'
require_relative 'assessor/helpers/config_templates'
require_relative 'assessor/helpers/dedup'
require_relative 'assessor/helpers/classifier'
require_relative 'assessor/runners/assessor'

module Legion
  module Extensions
    module Assessor
      extend Legion::Extensions::Core if Legion::Extensions.const_defined? :Core, false
    end
  end
end
