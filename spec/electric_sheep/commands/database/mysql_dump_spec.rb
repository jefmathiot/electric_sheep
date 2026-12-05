require 'spec_helper'
require 'timecop'

describe ElectricSheep::Commands::Database::MySQLDump do
  include Support::Command

  it {
    defines_options :user, :password, :exclude_tables, :single_transaction,
                    :routines, :triggers
  }

  it 'should have registered as the "mysql_dump" agent of type command' do
    ElectricSheep::Agents::Register.command('mysql_dump').must_equal subject
  end

  def expects_log
    logger.expects(:info).in_sequence(seq).with(
      'Creating a dump of the "$MyDatabase" MySQL database'
    )
  end

  def expects_db_stat(creds = [])
    query = 'SELECT sum(data_length+index_length) ' \
      "FROM information_schema.tables WHERE table_schema='\\$MyDatabase'"
    query << ' GROUP BY table_schema'
    shell.expects(:exec).in_sequence(seq).with(
      "echo \"#{query}\" | ", 'mysql --skip-column-names', *creds
    ).returns(out: '4096')
  end

  executing do
    let(:output_name) { '$MyDatabase-20140605-040302' }
    let(:output_ext) { '.sql' }
    let(:output_type) { :file }
    let(:database) do
      ElectricSheep::Resources::Database.new name: '$MyDatabase'
    end
    let(:input) { database }
    let(:consistency) { ' --single-transaction --routines --triggers' }

    before do
      agent_metadata.stubs(:single_transaction).returns(true)
      agent_metadata.stubs(:routines).returns(true)
      agent_metadata.stubs(:triggers).returns(true)
    end

    describe 'not excluding tables' do
      before do
        agent_metadata.stubs(:exclude_tables).returns(nil)
      end

      it 'executes the backup command' do
        agent_metadata.stubs(:user).returns(nil)
        agent_metadata.stubs(:password).returns(nil)
        escapes '$MyDatabase', output_path
        expects_db_stat
        ensure_execution ['mysqldump', consistency,
                          " \\$MyDatabase > #{safe_output_path}"]
      end

      it 'appends credentials to the command' do
        agent_metadata.stubs(:user).returns('$operator')
        agent_metadata.stubs(:password).returns('$secret')
        escapes '$operator', '$secret', '$MyDatabase', output_path
        creds = [' --user=', '\\$operator', ' --password=',
                 kind_of(ElectricSheep::Command::LoggerSafe)]
        expects_db_stat(creds)
        ensure_execution(%w(mysqldump)
                         .concat(creds)
                         .<<(consistency)
                         .<<(" \\$MyDatabase > #{safe_output_path}"))
      end
    end

    describe 'without routines and triggers' do
      before do
        agent_metadata.stubs(:routines).returns(false)
        agent_metadata.stubs(:triggers).returns(false)
        agent_metadata.stubs(:exclude_tables).returns(nil)
        agent_metadata.stubs(:user).returns(nil)
        agent_metadata.stubs(:password).returns(nil)
      end

      it 'drops both flags' do
        escapes '$MyDatabase', output_path
        expects_db_stat
        ensure_execution ['mysqldump', ' --single-transaction',
                          " \\$MyDatabase > #{safe_output_path}"]
      end
    end

    describe 'without a single transaction' do
      before do
        agent_metadata.stubs(:single_transaction).returns(false)
        agent_metadata.stubs(:exclude_tables).returns(nil)
        agent_metadata.stubs(:user).returns(nil)
        agent_metadata.stubs(:password).returns(nil)
      end

      it 'drops the flag but keeps routines and triggers' do
        escapes '$MyDatabase', output_path
        expects_db_stat
        ensure_execution ['mysqldump', ' --routines --triggers',
                          " \\$MyDatabase > #{safe_output_path}"]
      end
    end

    describe 'excluding tables' do
      before do
        agent_metadata.stubs(:user).returns(nil)
        agent_metadata.stubs(:password).returns(nil)
      end

      it 'excludes a single table' do
        agent_metadata.stubs(:exclude_tables).returns('$my_table')
        escapes '$MyDatabase', output_path, '$my_table'
        expects_db_stat
        ensure_execution(%w(mysqldump)
                         .<<(consistency)
                         .<<(' --ignore-table=\\$MyDatabase.\\$my_table')
                         .<<(" \\$MyDatabase > #{safe_output_path}"))
      end

      it 'excludes multiple tables' do
        agent_metadata.stubs(:exclude_tables).returns(['$table1', '$table2'])
        escapes '$MyDatabase', output_path, '$table1', '$table2'
        expects_db_stat
        ensure_execution(%w(mysqldump)
                         .<<(consistency)
                         .<<(' --ignore-table=\\$MyDatabase.\\$table1')
                         .<<(' --ignore-table=\\$MyDatabase.\\$table2')
                         .<<(" \\$MyDatabase > #{safe_output_path}"))
      end
    end
  end
end
