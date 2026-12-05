module ElectricSheep
  module Commands
    module Database
      class PostgreSQLDump
        include SQLDump

        register as: 'postgresql_dump'
        requires_tools 'pg_dump', 'psql', package: 'postgresql-client'
        requires_tools 'sudo', package: 'sudo',
                               condition: -> { option(:sudo_as) }

        FORMATS = %w[plain custom].freeze

        option :sudo_as
        option :login_host
        option :format, default: 'plain'

        def perform!
          ensure_valid_format!
          logger.info "Creating a dump of the \"#{input.basename}\" " \
                      'PostgreSQL database'
          file_resource(host, extension: custom_format? ? '.dump' : '.sql').tap do |dump|
            shell.exec(*cmd(dump))
          end
        end

        def stat_database(input)
          shell.exec(*database_size_cmd(input))[:out].chomp.to_i
        end

        private

        def cmd(dump)
          cmd_options
            .<<(" -d #{shell.safe(input.name)} >")
            .<<(" #{shell.safe(shell.expand_path(dump.path))}")
        end

        def cmd_options
          login_options('pg_dump')
            .concat(login_host_option)
            .concat(format_option)
            .concat(ignore_tables)
        end

        def database_size_cmd(input)
          login_options('psql')
            .concat(login_host_option)
            .<<(" -t -d #{shell.safe(input.name)}")
            .<<(" -c \"#{database_size_query(input.name)}\"")
        end

        def database_size_query(db)
          "SELECT pg_database_size('#{db}')"
        end

        def dump_format
          option(:format)
        end

        def custom_format?
          dump_format.to_s == 'custom'
        end

        def format_option
          custom_format? ? [' -Fc'] : []
        end

        def ensure_valid_format!
          return if dump_format.nil? || FORMATS.include?(dump_format.to_s)
          raise SheepException, 'Invalid PostgreSQL dump format ' \
                                "\"#{dump_format}\", expected " \
                                "#{FORMATS.map { |f| "\"#{f}\"" }.join(' or ')}"
        end

        def login_host_option
          return [] if option(:login_host).nil?
          [" -h #{shell.safe(option(:login_host))}"]
        end

        def login_options(base)
          [" #{base}"].tap do |cmd|
            password_option(cmd)
            sudo_option(cmd)
            cmd << ' --no-password' # Never prompt
            cmd << " -U #{shell.safe(option(:user))}" if option(:user)
          end
        end

        def password_option(cmd)
          return unless option(:password)
          cmd.unshift logger_safe(shell.safe(option(:password)))
          cmd.unshift 'PGPASSWORD='
        end

        def sudo_option(cmd)
          return unless option(:sudo_as)
          cmd.unshift "sudo -n -u #{shell.safe(option(:sudo_as))} "
        end

        def ignore_tables
          excluded_tables.map do |t|
            t = shell.safe(t)
            [" --exclude-table-data=#{t}", " --exclude-table=#{t}"]
          end.flatten
        end
      end
    end
  end
end
