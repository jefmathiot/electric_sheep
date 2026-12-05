require 'spec_helper'

describe ElectricSheep::Interactors::RsyncInteractor do
  let(:logger) { mock }
  let(:ssh_options) { ElectricSheep::Metadata::SshOptions.new }
  let(:job) do
    mock.tap do |job|
      job.stubs(:id).returns('my-job')
      job.stubs(:config).returns(stub(ssh_options: ssh_options))
    end
  end
  let(:host) do
    ElectricSheep::Metadata::Host.new(hostname: 'host.tld', ssh_port: 2222)
  end
  let(:rsync_options) { {} }
  let(:interactor) { subject.new(host, job, 'johndoe', logger, rsync_options) }
  let(:local) { mock }
  let(:known_hosts) { File.expand_path('~/.ssh/known_hosts') }

  before do
    interactor.stubs(:private_key).returns('KEY')
    ElectricSheep::Interactors::SshInteractor::PrivateKey
      .stubs(:validate!).with('KEY').returns('KEY')
  end

  def input(path, directory)
    stub(path: path, directory?: directory)
  end

  def esc(value)
    Shellwords.escape(value)
  end

  def keyfile_in(cmd)
    cmd[%r{-i\\ (/\S+?)\\ -o}, 1]
  end

  # Asserts the command, and the key file while the command runs
  def expects_rsync(expected)
    local.expects(:exec).with do |cmd|
      @keyfile = keyfile_in(cmd)
      @mode = File.stat(@keyfile).mode & 0o777
      @content = File.read(@keyfile)
      cmd.sub(@keyfile, 'KEYFILE') == expected
    end
  end

  def rsync(src, dest, flags: '', checking: 'accept-new', hosts: known_hosts)
    ssh = 'ssh -p 2222 -i KEYFILE -o IdentitiesOnly=yes -o BatchMode=yes ' \
          "-o StrictHostKeyChecking=#{checking} -o UserKnownHostsFile=#{hosts}"
    "rsync -a --partial #{flags}-e #{esc(ssh)} #{esc(src)} #{esc(dest)}"
  end

  describe 'uploading' do
    let(:output) { stub(path: 'out') }
    let(:remote_out) { 'johndoe@host.tld:/remote/out' }

    before do
      local.stubs(:expand_path).with('in').returns('/local/in')
      interactor.stubs(:expand_path).with('out').returns('/remote/out')
    end

    it 'uploads a file' do
      expects_rsync(rsync('/local/in', remote_out))
      interactor.upload!(input('in', false), output, local)
    end

    it 'uploads a directory with trailing slashes' do
      expects_rsync(rsync('/local/in/', "#{remote_out}/"))
      interactor.upload!(input('in', true), output, local)
    end

    it 'writes the key to a private temporary file, then deletes it' do
      expects_rsync(rsync('/local/in', remote_out))
      interactor.upload!(input('in', false), output, local)
      @mode.must_equal 0o600
      @content.must_equal "KEY\n"
      File.exist?(@keyfile).must_equal false
    end

    it 'deletes the key file on failure' do
      local.expects(:exec).with do |cmd|
        @keyfile = keyfile_in(cmd)
      end.raises(RuntimeError)
      proc { interactor.upload!(input('in', false), output, local) }
        .must_raise RuntimeError
      File.exist?(@keyfile).must_equal false
    end

    describe 'with options' do
      let(:rsync_options) do
        { compress: true, options: ['--bwlimit=10', '--exclude=a b'] }
      end
      let(:ssh_options) do
        ElectricSheep::Metadata::SshOptions
          .new(known_hosts: '/path/to/known_hosts', host_key_checking: 'strict')
      end

      it 'adds compression, custom options and strict host key checking' do
        expects_rsync(
          rsync('/local/in', remote_out,
                flags: "-z --bwlimit\\=10 #{esc('--exclude=a b')} ",
                checking: 'yes', hosts: '/path/to/known_hosts')
        )
        interactor.upload!(input('in', false), output, local)
      end
    end
  end

  describe 'downloading' do
    let(:output) { stub(path: 'out') }

    before do
      interactor.stubs(:expand_path).with('in').returns('/remote/in')
      local.stubs(:expand_path).with('out').returns('/local/out')
    end

    it 'downloads a file' do
      expects_rsync(rsync('johndoe@host.tld:/remote/in', '/local/out'))
      interactor.download!(input('in', false), output, local)
    end

    it 'downloads a directory' do
      expects_rsync(rsync('johndoe@host.tld:/remote/in/', '/local/out/'))
      interactor.download!(input('in', true), output, local)
    end
  end

  describe 'retention contract' do
    it 'lists the entries of a directory' do
      interactor.expects(:exec)
                .with('if [ -d /backups ]; then ls -A1 /backups; fi')
                .returns(out: "a\nb c\n", err: '', exit_status: 0)
      interactor.list_files('/backups').must_equal ['a', 'b c']
    end

    it 'returns no files for a missing directory' do
      interactor.expects(:exec).returns(out: '', err: '', exit_status: 0)
      interactor.list_files('/nope').must_equal []
    end

    it 'deletes an entry' do
      interactor.expects(:exec).with('rm -rf /backups/b\ c')
      interactor.delete_entry!('/backups', 'b c')
    end

    it 'refuses unsafe entry names' do
      ['', '.', '..', 'a/b'].each do |name|
        proc { interactor.delete_entry!('/backups', name) }
          .must_raise ElectricSheep::SheepException
      end
    end
  end
end
