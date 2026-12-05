module ElectricSheep
  module Metadata
    class Transport < Agent
      include Monitor

      option :action, required: true
      option :to, required: true
      # Retention: an Integer (the last n artifacts) or a Hash with the keys
      # last, daily, weekly and monthly
      option :keep

      def validate
        Retention.errors_for(option(:keep)).each do |message|
          errors.add(:keep, message)
        end
        super
      end

      def copy?
        action == :copy
      end

      def move?
        action == :move
      end
    end
  end
end
