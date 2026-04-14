# frozen_string_literal: true

module Legion
  module Extensions
    module Assessor
      module Transport
        module Exchanges
          class Assessor < Legion::Transport::Exchange
            def exchange_name
              'lex.assessor'
            end

            def exchange_options
              { type: 'topic', durable: true }
            end
          end
        end
      end
    end
  end
end
