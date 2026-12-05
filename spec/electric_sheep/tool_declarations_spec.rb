require 'spec_helper'

# The tools each agent declares, by scope
describe 'Required tools declarations' do
  def declared(klazz, scope)
    klazz.tool_declarations.select { |t| t.scope == scope }.map(&:name)
  end

  def package_of(klazz, name)
    klazz.tool_declarations.find { |t| t.name == name }.package
  end

  {
    ElectricSheep::Commands::AgeEncrypt => %w[age],
    ElectricSheep::Commands::Encrypt => %w[gpg],
    ElectricSheep::Commands::Compression::TarGz => %w[tar],
    ElectricSheep::Commands::Compression::TarZstd => %w[tar zstd],
    ElectricSheep::Commands::Database::MySQLDump => %w[mysqldump mysql],
    ElectricSheep::Commands::Database::PostgreSQLDump => %w[pg_dump psql sudo],
    ElectricSheep::Commands::Database::MongoDBDump => %w[mongodump mongosh],
    ElectricSheep::Commands::Database::RedisDump => %w[redis-cli]
  }.each do |klazz, tools|
    it "#{klazz.name.demodulize} needs #{tools.join(', ')} on its host" do
      declared(klazz, :host).must_equal tools
    end
  end

  it 'encrypt also needs gpg on the master' do
    declared(ElectricSheep::Commands::Encrypt, :master).must_equal %w[gpg]
  end

  it 'gives a package hint for the MySQL client' do
    package_of(ElectricSheep::Commands::Database::MySQLDump, 'mysqldump')
      .must_equal 'default-mysql-client | mariadb-client'
  end

  describe ElectricSheep::Commands::Database::PostgreSQLDump do
    let(:agent_metadata) { mock }
    let(:command) { subject.new(mock, mock, mock, mock, agent_metadata) }

    it 'only needs sudo with sudo_as' do
      agent_metadata.stubs(:sudo_as).returns(nil)
      command.required_tools(:host).map(&:name).must_equal %w[pg_dump psql]
      agent_metadata.stubs(:sudo_as).returns('postgres')
      command.required_tools(:host).map(&:name)
             .must_equal %w[pg_dump psql sudo]
    end
  end

  it 'rsync needs rsync and ssh on the master, rsync on the remote host' do
    declared(ElectricSheep::Transports::Rsync, :master)
      .must_equal %w[rsync ssh]
    declared(ElectricSheep::Transports::Rsync, :host).must_equal %w[rsync]
  end

  it 'rclone needs rclone on the master' do
    declared(ElectricSheep::Transports::Rclone, :master).must_equal %w[rclone]
    declared(ElectricSheep::Transports::Rclone, :host).must_be_empty
  end

  [ElectricSheep::Transports::SCP, ElectricSheep::Transports::SFTP,
   ElectricSheep::Transports::S3].each do |klazz|
    it "#{klazz.name.demodulize} needs no tool" do
      klazz.tool_declarations.must_be_empty
    end
  end
end

describe 'Checking the required tools' do
  let(:checker) { ElectricSheep::RequiredTools::Checker }
  let(:logger) { stub_everything }

  describe ElectricSheep::Shell::Base do
    let(:checked_command) do
      Class.new do
        include ElectricSheep::Command

        requires_tools 'age', package: 'age'
        requires_tools 'gpg', on: :master

        def run!
          :ran
        end
      end
    end

    let(:shell_metadata) { ElectricSheep::Metadata::Shell.new(ElectricSheep::Config.new) }
    let(:input) { mock }
    let(:job) { mock }
    let(:host) { stub(to_s: 'db-server', local?: false) }
    let(:shell) { subject.new(host, job, input, logger) }
    let(:interactor) { mock }

    before do
      shell.instance_variable_set(:@interactor, interactor)
      interactor.stubs(:in_session).yields
      cmd = ElectricSheep::Metadata::Command.new(
        ElectricSheep::Config.new, id: 'checked', type: 'checked'
      )
      cmd.stubs(:agent_klazz).returns(checked_command)
      shell_metadata.stubs(:pipelined).yields(cmd, input)
    end

    it 'checks the host and the master of a remote shell' do
      checker.expects(:ensure!).with { |t, e, l, _| names(t, e, l) == [%w[age], interactor, 'db-server'] }
      checker.expects(:ensure!).with { |t, e, l, _| names(t, e, l) == [%w[gpg], ElectricSheep::Spawn, 'localhost'] }
      shell.perform!(shell_metadata)
    end

    it 'checks everything on the interactor of a local shell' do
      host.stubs(:local?).returns(true)
      checker.expects(:ensure!).with { |t, e, l, _| names(t, e, l) == [%w[age gpg], interactor, 'db-server'] }
      checker.expects(:ensure!).with([], ElectricSheep::Spawn, 'localhost', logger)
      shell.perform!(shell_metadata)
    end

    it 'fails the command before it runs when a tool is missing' do
      interactor.expects(:exec).returns(out: 'age', err: '', exit_status: 0)
      ElectricSheep::Spawn.stubs(:exec).returns(out: '', err: '', exit_status: 0)
      checked_command.any_instance.expects(:run!).never
      error = proc { shell.perform!(shell_metadata) }
              .must_raise ElectricSheep::SheepException
      error.message.must_equal 'Missing tool "age" on host "db-server" ' \
                               '(Debian/Ubuntu package: age)'
    end

    def names(tools, executor, label)
      [tools.map(&:name), executor, label]
    end
  end

  describe ElectricSheep::Transports::Rsync do
    let(:job) { ElectricSheep::Metadata::Job.new(id: 'some-job') }
    let(:hosts) { ElectricSheep::Metadata::Hosts.new }
    let(:input) { stub(local?: true) }
    let(:agent_metadata) { stub(action: :copy) }
    let(:transport) { subject.new(job, logger, hosts, input, agent_metadata) }
    let(:local) { mock }
    let(:remote) { stub(host: stub(to_s: 'backup-server')) }

    before do
      transport.stubs(:local_interactor).returns(local)
      transport.stubs(:remote_interactor).returns(remote)
    end

    it 'checks the local binaries before anything else' do
      local.expects(:exec).returns(out: "rsync\nssh", exit_status: 0)
      local.expects(:in_session).never
      error = proc { transport.run! }.must_raise ElectricSheep::SheepException
      error.message.must_equal(
        'Missing tool "rsync" on host "localhost" (Debian/Ubuntu package: rsync); ' \
        'Missing tool "ssh" on host "localhost" (Debian/Ubuntu package: openssh-client)'
      )
    end

    it 'checks rsync on the remote host once the sessions are open' do
      local.expects(:exec).returns(out: '', exit_status: 0)
      local.stubs(:in_session).yields
      remote.stubs(:in_session).yields
      remote.expects(:exec).returns(out: 'rsync', exit_status: 0)
      transport.expects(:perform_upload).never
      transport.stubs(:log_run)
      error = proc { transport.run! }.must_raise ElectricSheep::SheepException
      error.message.must_equal 'Missing tool "rsync" on host "backup-server" ' \
                               '(Debian/Ubuntu package: rsync)'
    end
  end
end
