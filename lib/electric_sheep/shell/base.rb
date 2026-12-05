module ElectricSheep
  module Shell
    class Base
      include Helpers::ShellSafe

      alias safe shell_safe
      delegate :expand_path, :exec, to: :interactor
      delegate :stat_file, :stat_directory, :stat_filesystem, to: :interactor

      attr_reader :interactor, :host, :input

      def initialize(host, job, input, logger)
        @host = host
        @job = job
        @input = input
        @logger = logger
      end

      def perform!(metadata)
        interactor.in_session do
          metadata.pipelined(input, @job) do |cmd_metadata, cmd_input|
            klazz = cmd_metadata.agent_klazz
            command = klazz.new(@job, @logger, self, cmd_input, cmd_metadata)
            cmd_metadata.monitored do
              ensure_tools!(command)
              command.run!
            end
          end
        end
      end

      # Tools are looked up where they are used: on the host of the shell, and
      # on the master for the ones used locally by a remote command.
      def ensure_tools!(command)
        host_tools = command.required_tools(:host)
        master_tools = command.required_tools(:master)
        return if (host_tools + master_tools).empty?

        host_tools, master_tools = split_tools(host_tools, master_tools)
        checker = RequiredTools::Checker
        checker.ensure!(host_tools, interactor, host.to_s, @logger)
        checker.ensure!(master_tools, Spawn, checker::MASTER, @logger)
      end

      def local?
        @host.local?
      end

      def remote?
        !@host.local?
      end

      private

      # A local shell is the master: everything is checked in one go
      def split_tools(host_tools, master_tools)
        local? ? [host_tools + master_tools, []] : [host_tools, master_tools]
      end
    end
  end
end
