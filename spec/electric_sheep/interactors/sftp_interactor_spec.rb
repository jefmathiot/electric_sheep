require 'spec_helper'

describe ElectricSheep::Interactors::SftpInteractor do
  let(:logger) { mock }
  let(:ssh_options) { ElectricSheep::Metadata::SshOptions.new }
  let(:job) do
    mock.tap do |job|
      job.stubs(:id).returns('my-job')
      job.stubs(:config).returns(stub(ssh_options: ssh_options))
    end
  end
  let(:host) { ElectricSheep::Metadata::Host.new(hostname: 'host.tld') }
  let(:interactor) { subject.new(host, job, 'johndoe', logger) }
  let(:sftp) { mock }
  let(:local) { mock }

  def entry(name)
    stub(name: name)
  end

  it 'is an SSH interactor (same session setup)' do
    subject.ancestors.must_include ElectricSheep::Interactors::SshInteractor
  end

  describe 'SFTP channel' do
    let(:ssh_session) { stub }

    before { interactor.stubs(:session).returns(ssh_session) }

    it 'opens a channel per operation and closes it' do
      Net::SFTP::Session.expects(:new).with(ssh_session)
                        .returns(stub(connect!: sftp))
      sftp.expects(:close_channel)
      interactor.with_sftp { |s| s.must_equal sftp }
    end

    it 'closes the channel on errors' do
      Net::SFTP::Session.stubs(:new).returns(stub(connect!: sftp))
      sftp.expects(:close_channel)
      proc { interactor.with_sftp { raise 'boom' } }.must_raise RuntimeError
    end
  end

  describe 'transfering resources' do
    before do
      interactor.stubs(:session)
      Net::SFTP::Session.stubs(:new).returns(stub(connect!: sftp))
      sftp.stubs(:close_channel)
      interactor.stubs(:expand_path).with('remote').returns('/path/remote')
      local.stubs(:expand_path).with('local').returns('/path/local')
    end

    [false, true].each do |directory|
      type = directory ? 'directory' : 'file'

      it "uploads a #{type}" do
        if directory
          interactor.expects(:exec).with("mkdir -p #{'/path'.shellescape}")
        else
          interactor.expects(:exec).never
        end
        sftp.expects(:upload!)
            .with('/path/local', '/path/remote', mkdir: true)
        interactor.upload!(stub(path: 'local', directory?: directory),
                           stub(path: 'remote'), local)
      end

      it "downloads a #{type}" do
        sftp.expects(:download!)
            .with('/path/remote', '/path/local', recursive: directory)
        interactor.download!(stub(path: 'remote', directory?: directory),
                             stub(path: 'local'), local)
      end
    end
  end

  describe 'retention contract' do
    before do
      interactor.stubs(:session)
      Net::SFTP::Session.stubs(:new).returns(stub(connect!: sftp))
      sftp.stubs(:close_channel)
    end

    it 'lists entries without . and ..' do
      sftp.expects(:dir).returns(
        mock.tap do |dir|
          dir.expects(:entries).with('/b')
             .returns([entry('.'), entry('..'), entry('a'), entry('b')])
        end
      )
      interactor.list_files('/b').must_equal %w[a b]
    end

    it 'returns [] if the directory does not exist' do
      response = stub(code: 2, message: 'no such file', to_s: 'no such file')
      error = Net::SFTP::StatusException.new(response)
      sftp.expects(:dir).returns(mock.tap { |d| d.expects(:entries).raises(error) })
      interactor.list_files('/b').must_equal []
    end

    it 'raises other SFTP errors' do
      response = stub(code: 3, message: 'denied', to_s: 'denied')
      error = Net::SFTP::StatusException.new(response)
      sftp.expects(:dir).returns(mock.tap { |d| d.expects(:entries).raises(error) })
      proc { interactor.list_files('/b') }
        .must_raise Net::SFTP::StatusException
    end

    it 'deletes a file' do
      sftp.expects(:lstat!).with('/b/f').returns(stub(directory?: false))
      sftp.expects(:remove!).with('/b/f')
      interactor.delete_entry!('/b', 'f')
    end

    it 'deletes a directory recursively' do
      seq = sequence('delete')
      sftp.stubs(:dir).returns(
        mock.tap do |dir|
          dir.expects(:entries).with('/b/d').returns([entry('.'), entry('x')])
        end
      )
      sftp.expects(:lstat!).with('/b/d').in_sequence(seq)
          .returns(stub(directory?: true))
      sftp.expects(:lstat!).with('/b/d/x').in_sequence(seq)
          .returns(stub(directory?: false))
      sftp.expects(:remove!).with('/b/d/x').in_sequence(seq)
      sftp.expects(:rmdir!).with('/b/d').in_sequence(seq)
      interactor.delete_entry!('/b', 'd')
    end

    it 'refuses unsafe entry names' do
      ['', '.', '..', 'a/b'].each do |name|
        proc { interactor.delete_entry!('/b', name) }
          .must_raise ElectricSheep::SheepException
      end
    end
  end
end
