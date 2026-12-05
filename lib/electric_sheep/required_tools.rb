module ElectricSheep
  # Declares the external tools an agent (command or transport) needs, and
  # checks they are available before it runs.
  #
  #   requires_tools 'mysqldump', 'mysql',
  #                  package: 'default-mysql-client | mariadb-client'
  #   requires_tools 'sudo', package: 'sudo', condition: -> { option(:sudo_as) }
  #
  # A tool is looked up on the host where the agent runs (`on: :host`, the
  # default for commands: the local or remote shell, the remote side of a
  # transport) or on the master (`on: :master`, the default for transports).
  module RequiredTools
    extend ActiveSupport::Concern

    Tool = Struct.new(:name, :package, :scope, :condition)

    included do
      class_attribute :tool_declarations, instance_writer: false,
                                          default: []
    end

    module ClassMethods
      def requires_tools(*names, package: nil, on: nil, condition: nil)
        scope = on || default_tool_scope
        self.tool_declarations = tool_declarations + names.map do |name|
          Tool.new(name.to_s, package, scope, condition)
        end
      end

      def default_tool_scope
        :host
      end
    end

    # Tools needed for the given scope, honoring the conditions.
    def required_tools(scope)
      tool_declarations.select do |tool|
        tool.scope == scope &&
          (tool.condition.nil? || instance_exec(&tool.condition))
      end
    end

    # Checks the tools of a scope, using the executor yielded by the block
    # (only built when there is something to check). The label defaults to
    # the host of the executor.
    def ensure_tools!(scope, label = nil)
      tools = required_tools(scope)
      return if tools.empty?

      executor = yield
      Checker.ensure!(tools, executor, label || executor.host.to_s,
                      respond_to?(:logger) ? logger : nil)
    end

    # Checks the tools are available through an executor (an interactor or
    # Spawn). Local executions and remote ones are designated by a label.
    class Checker
      MASTER = 'localhost'.freeze

      # Only positive results are remembered: a tool installed meanwhile is
      # picked up by the next run.
      @available = {}

      class << self
        include Helpers::ShellSafe

        def reset!
          @available = {}
        end

        def ensure!(tools, executor, label, logger = nil)
          pending = tools.uniq(&:name)
                         .reject { |tool| @available[[label, tool.name]] }
          return if pending.empty?

          missing = missing_names(pending, executor, logger)
          (pending.map(&:name) - missing).each do |name|
            @available[[label, name]] = true
          end
          raise_missing!(pending.select { |t| missing.include?(t.name) }, label)
        end

        private

        # One exec for all the tools. The script always exits with 0 and
        # prints the missing names, so that a failure of the exec itself
        # (connection issue...) is distinguishable and left to surface later.
        def missing_names(tools, executor, logger)
          result = executor.exec(script(tools))
          return skip(logger, result[:err]) unless result[:exit_status].to_i.zero?

          result[:out].to_s.split("\n").map(&:strip)
        rescue StandardError => e
          skip(logger, e.message)
        end

        def script(tools)
          tools.map do |tool|
            name = shell_safe(tool.name)
            "command -v #{name} >/dev/null 2>&1 || echo #{name}"
          end.join('; ')
        end

        def skip(logger, reason)
          logger&.debug "Unable to check for the required tools: #{reason}"
          []
        end

        def raise_missing!(missing, label)
          return if missing.empty?

          messages = missing.group_by(&:package).map do |package, tools|
            message(tools.map(&:name), package, label)
          end
          raise SheepException, messages.join('; ')
        end

        def message(names, package, label)
          noun = names.one? ? 'tool' : 'tools'
          text = "Missing #{noun} #{names.map { |n| "\"#{n}\"" }.join(', ')} " \
                 "on host \"#{label}\""
          package ? "#{text} (Debian/Ubuntu package: #{package})" : text
        end
      end
    end

    # Convenience for code running on the master without an agent (CLI).
    def self.ensure_on_master!(*names, package: nil)
      tools = names.map { |n| Tool.new(n.to_s, package, :master, nil) }
      Checker.ensure!(tools, Spawn, Checker::MASTER)
    end
  end
end
