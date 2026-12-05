module ElectricSheep
  module Commands
    module Database
      class MySQLDump
        include SQLDump

        register as: 'mysql_dump'
        requires_tools 'mysqldump', 'mysql',
                       package: 'default-mysql-client | mariadb-client'

        option :user
        option :password, secret: true
        option :single_transaction, default: true
        option :routines, default: true
        option :triggers, default: true

        def perform!
          logger.info "Creating a dump of the \"#{input.basename}\" " \
                      'MySQL database'
          file_resource(host, extension: '.sql').tap do |dump|
            shell.exec(*dump_cmd(dump))
          end
        end

        def stat_database(input)
          shell.exec(*database_size_cmd(input))[:out].chomp.to_i
        end

        private

        def dump_cmd(dump)
          ['mysqldump']
            .concat(credentials)
            .concat(consistency_options)
            .concat(ignore_tables)
            .<< " #{shell.safe(input.name)} > "
            .<< shell.safe(shell.expand_path(dump.path))
        end

        def database_size_cmd(input)
          [
            "echo \"#{database_size_query(input.name)}\" | ",
            'mysql --skip-column-names'
          ].concat(credentials)
        end

        def database_size_query(db)
          query = 'SELECT sum(data_length+index_length)' \
                  ' FROM information_schema.tables' \
                  " WHERE table_schema='#{shell.safe(db)}'"
          query << ' GROUP BY table_schema'
        end

        def credentials
          return [] if option(:user).nil?
          [
            ' --user=',
            shell.safe(option(:user)),
            ' --password=',
            logger_safe(shell.safe(option(:password)))
          ]
        end

        # Consistent InnoDB dumps including stored procedures and triggers.
        def consistency_options
          flags = ''
          flags << ' --single-transaction' if option(:single_transaction)
          flags << ' --routines' if option(:routines)
          flags << ' --triggers' if option(:triggers)
          [flags]
        end

        def ignore_tables
          db = shell.safe(input.name)
          excluded_tables.map do |t|
            " --ignore-table=#{db}.#{shell.safe(t)}"
          end
        end
      end
    end
  end
end
