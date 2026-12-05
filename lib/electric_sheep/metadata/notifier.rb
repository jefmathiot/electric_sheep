module ElectricSheep
  module Metadata
    class Notifier < Agent
      CONDITIONS = %i[always failure success change].freeze

      # When to notify, shared by all notifiers: always (default), failure,
      # success, or change (job status differs from the previous run).
      option :on, default: :always

      def validate
        unless CONDITIONS.include?(condition)
          errors.add(:on, "Invalid notification condition \"#{option(:on)}\"" \
                          ", expected one of: #{CONDITIONS.join(', ')}")
        end
        super
      end

      def condition
        value = option(:on)
        value.respond_to?(:to_sym) ? value.to_sym : value
      end
    end
  end
end
