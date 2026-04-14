# frozen_string_literal: true

module Legion
  module Extensions
    module Assessor
      module Transport
        module Queues
          class Assessor < Legion::Transport::Queue
            def queue_name
              'lex.assessor.runners.assessor'
            end

            def queue_options
              { durable: true }
            end

            def routing_key
              'lex.assessor.runners.assessor.#'
            end

            def exchange
              Exchanges::Assessor
            end
          end
        end
      end
    end
  end
end
