require 'spec_helper'
require 'timecop'

describe ElectricSheep::Commands::Database::RedisDump do
  include Support::Command

  it { defines_options :redis_host, :port, :user, :password }

  ensure_registration 'redis_dump'

  def expects_log
    logger.expects(:info).in_sequence(seq).with(
      'Creating a dump of the "cache" Redis instance'
    )
  end

  def stub_metadata(options = {})
    [:redis_host, :port, :user, :password].each do |attr|
      agent_metadata.stubs(attr).returns(options[attr])
    end
  end

  def expects_db_stat(prolog, options)
    cmd = prolog + ['redis-cli'] + options + [' INFO memory']
    shell.expects(:exec).in_sequence(seq).with(*cmd)
         .returns(out: "# Memory\r\nused_memory:4096\r\nused_memory_human:4K\r\n")
  end

  executing do
    let(:output_name) { 'cache-20140605-040302' }
    let(:output_ext) { '.rdb' }
    let(:output_type) { :file }
    let(:input) { ElectricSheep::Resources::Database.new name: 'cache' }
    let(:dump) { [" --rdb #{safe_output_path}", ' > /dev/null'] }

    it 'dumps the local instance' do
      stub_metadata
      escapes output_path
      expects_db_stat [], []
      ensure_execution ['redis-cli', *dump]
    end

    it 'passes connection options' do
      stub_metadata redis_host: 'redis.local', port: 6380, user: '$app'
      escapes output_path, 'redis.local', '6380', '$app'
      opts = [' -h redis.local', ' -p 6380', ' --user \$app']
      expects_db_stat [], opts
      ensure_execution ['redis-cli', *opts, *dump]
    end

    it 'passes the password through the environment' do
      stub_metadata password: 's3 cret'
      escapes output_path, 's3 cret'
      safe = kind_of(ElectricSheep::Command::LoggerSafe)
      expects_db_stat ['REDISCLI_AUTH=', safe, ' '], []
      ensure_execution ['REDISCLI_AUTH=', safe, ' ', 'redis-cli', *dump]
    end
  end

  it 'never exposes the password when logged' do
    ElectricSheep::Command::LoggerSafe.new('secret').to_s.wont_match(/secret/)
  end
end
