require 'spec_helper'

describe ElectricSheep::Transports::SFTP do
  include Support::Transport
  include Support::Options

  it { defines_options :as }

  let(:input) { mock }
  let(:sftp) { subject.new(job, logger, hosts, input, agent_metadata) }

  before do
    agent_metadata.stubs(:as).returns('user')
    agent_metadata.stubs(:to).returns('some-host')
  end

  it 'creates an SFTP interactor on the target host' do
    input.stubs(:local?).returns(true)
    sftp.expects(:host).with('some-host').returns(host = mock)
    ElectricSheep::Interactors::SftpInteractor
      .expects(:new).with(host, job, 'user', logger)
      .returns(interactor = Object.new)
    sftp.remote_interactor.must_equal interactor
  end

  it 'creates an SFTP interactor on the host of the input resource' do
    input.stubs(:local?).returns(false)
    input.expects(:host).returns(host = mock)
    ElectricSheep::Interactors::SftpInteractor
      .expects(:new).with(host, job, 'user', logger)
      .returns(interactor = Object.new)
    sftp.remote_interactor.must_equal interactor
  end

  it 'builds a remote resource' do
    input.stubs(:type).returns('directory')
    sftp.expects(:host).with('some-host').returns(host = mock)
    sftp.expects(:directory_resource).with(host).returns(output = mock)
    sftp.remote_resource.must_equal output
  end

  it 'is registered as the "sftp" transport' do
    ElectricSheep::Agents::Register.transport('sftp').must_equal subject
  end
end
