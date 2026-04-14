# frozen_string_literal: true

return unless defined?(Legion::Extensions::Actors::Subscription)

module Legion
  module Extensions
    module Assessor
      module Actor
        class Assessor < Legion::Extensions::Actors::Subscription
          def runner_function
            'assess'
          end

          def check_subtask?
            true
          end

          def generate_task?
            false
          end
        end
      end
    end
  end
end
