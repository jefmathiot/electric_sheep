module ElectricSheep
  module Commands
    module Database
      # Dumps a whole Redis instance (the resource name is informative only)
      # by asking the server for a full snapshot with "redis-cli --rdb".
      class RedisDump
        include Command

        register as: 'redis_dump'
        requires_tools 'redis-cli', package: 'redis-tools'

        option :redis_host
        option :port
        option :user
        option :password, secret: true

        def perform!
          logger.info "Creating a dump of the \"#{input.basename}\" " \
                      'Redis instance'
          file_resource(host, extension: '.rdb').tap do |dump|
            shell.exec(*dump_cmd(dump))
          end
        end

        def stat_database(_input)
          out = shell.exec(*info_cmd)[:out].to_s
          out[/^used_memory:(\d+)/, 1].to_i
        end

        private

        def dump_cmd(dump)
          cli
            .<<(" --rdb #{shell.safe(shell.expand_path(dump.path))}")
            .<<(' > /dev/null')
        end

        def info_cmd
          cli.<<(' INFO memory')
        end

        def cli
          auth + ['redis-cli'] + connection_options
        end

        # The password goes through the environment so that it appears neither
        # in the process list nor in the logs.
        def auth
          return [] unless option(:password)

          ['REDISCLI_AUTH=', logger_safe(shell.safe(option(:password))), ' ']
        end

        def connection_options
          [
            flag(' -h', :redis_host), flag(' -p', :port), flag(' --user', :user)
          ].compact
        end

        def flag(name, option_name)
          value = option(option_name)
          "#{name} #{shell.safe(value.to_s)}" if value
        end
      end
    end
  end
end
