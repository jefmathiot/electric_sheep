require 'open3'

module ElectricSheep
  module Spawn
    class << self
      def exec(cmd, logger = nil)
        out, err, status = Open3.capture3(cmd)
        {
          out: output(out, logger),
          err: err.to_s.chomp,
          exit_status: status.exitstatus || 1
        }
      end

      private

      def output(out, logger)
        out.to_s.chomp.tap do |output|
          logger&.debug(output) unless output.empty?
        end
      end
    end
  end
end
