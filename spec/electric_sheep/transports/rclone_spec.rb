require 'spec_helper'

describe ElectricSheep::Transports::Rclone do
  include Support::Transport
  include Support::Options

  it { defines_options :config, :flags }

  let(:input) { mock }
  let(:rclone) { subject.new(job, logger, hosts, input, agent_metadata) }

  it 'is registered as the "rclone" transport' do
    ElectricSheep::Agents::Register.transport('rclone').must_equal subject
  end

  it 'creates an rclone interactor' do
    agent_metadata.stubs(:option).with(:config).returns('/rclone.conf')
    agent_metadata.stubs(:option).with(:flags).returns(['--x'])
    ElectricSheep::Interactors::RcloneInteractor
      .expects(:new)
      .with(rclone.send(:local_interactor),
            config: '/rclone.conf', flags: ['--x'])
      .returns(interactor = Object.new)
    rclone.remote_interactor.must_equal interactor
  end

  describe 'with a real directory input' do
    let(:input) do
      ElectricSheep::Resources::Directory.new(
        host: hosts.localhost, path: '/tmp/dummy-directory'
      )
    end

    it 'builds a remote directory without an extension' do
      agent_metadata.stubs(:to).returns('store:bucket/path')
      resource = rclone.remote_resource
      resource.directory?.must_equal true
      resource.path.must_match(%r{^bucket/path/dummy-directory-\d{8}-\d{6}$})
    end
  end

  describe 'building resources' do
    before do
      input.stubs(:basename).returns('file')
      input.stubs(:extension).returns('.ext')
      input.stubs(:timestamp?).returns(false)
    end

    it 'builds a remote object for a file' do
      input.stubs(:directory?).returns(false)
      agent_metadata.stubs(:to).returns('store:bucket/path')
      resource = rclone.remote_resource
      resource.must_be_instance_of ElectricSheep::Resources::RcloneObject
      resource.remote.must_equal 'store'
      resource.directory?.must_equal false
      resource.path.must_match(%r{^bucket/path/file-\d{8}-\d{6}\.ext$})
    end

    it 'builds a remote object for a directory at the root of the remote' do
      input.stubs(:directory?).returns(true)
      agent_metadata.stubs(:to).returns('store:')
      resource = rclone.remote_resource
      resource.directory?.must_equal true
      resource.path.must_match(/^file-\d{8}-\d{6}\.ext$/)
    end

    it 'builds a local file when downloading a file' do
      input.stubs(:directory?).returns(false)
      rclone.expects(:file_resource).with(hosts.localhost).returns(out = mock)
      rclone.local_resource.must_equal out
    end

    it 'builds a local directory when downloading a directory' do
      input.stubs(:directory?).returns(true)
      rclone.expects(:directory_resource)
            .with(hosts.localhost).returns(out = mock)
      rclone.local_resource.must_equal out
    end
  end
end
