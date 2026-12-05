require 'fileutils'

module ElectricSheep
  module Notifiers
    # Persists the last status of a job on the master, in the local job
    # working directory, to support the "change" notification condition.
    # Any I/O failure is swallowed: the status is then unknown.
    class StatusStore
      FILENAME = '.last_status'.freeze

      def initialize(host, job)
        @host = host
        @job = job
      end

      def read
        value = File.read(path).strip
        value.empty? ? nil : value.to_sym
      rescue StandardError
        nil
      end

      def write(status)
        FileUtils.mkdir_p(File.dirname(path), mode: 0o700)
        File.write(path, status.to_s)
        true
      rescue StandardError
        false
      end

      def path
        File.join(expand(@host.working_directory || '$HOME/.electric_sheep'),
                  @job.id.to_s.downcase, FILENAME)
      end

      private

      def expand(dir)
        dir.gsub(%r{\$\{HOME\}|\$HOME|\A~(?=/|\z)}) { Dir.home }
      end
    end
  end
end
