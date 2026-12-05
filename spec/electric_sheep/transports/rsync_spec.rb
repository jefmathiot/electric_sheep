require 'spec_helper'

describe ElectricSheep::Transports::Rsync do
  include Support::Transport
  include Support::Options

  it { defines_options :as, :options, :compress }

  let(:input) { mock }
  let(:rsync) { subject.new(job, logger, hosts, input, agent_metadata) }

  before do
    agent_metadata.stubs(:as).returns('user')
    agent_metadata.stubs(:to).returns('some-host')
    agent_metadata.stubs(:option).with(:compress).returns(true)
    agent_metadata.stubs(:option).with(:options).returns(['--bwlimit=10'])
  end

  it 'creates an rsync interactor on the target host' do
    input.stubs(:local?).returns(true)
    rsync.expects(:host).with('some-host').returns(host = mock)
    ElectricSheep::Interactors::RsyncInteractor
      .expects(:new)
      .with(host, job, 'user', logger,
            compress: true, options: ['--bwlimit=10'])
      .returns(interactor = Object.new)
    rsync.remote_interactor.must_equal interactor
  end

  it 'creates an rsync interactor on the host of the input resource' do
    input.stubs(:local?).returns(false)
    input.expects(:host).returns(host = mock)
    ElectricSheep::Interactors::RsyncInteractor
      .expects(:new).with(host, job, 'user', logger, anything)
      .returns(interactor = Object.new)
    rsync.remote_interactor.must_equal interactor
  end

  it 'builds a remote resource' do
    input.stubs(:type).returns('file')
    rsync.expects(:host).with('some-host').returns(host = mock)
    rsync.expects(:file_resource).with(host).returns(output = mock)
    rsync.remote_resource.must_equal output
  end

  it 'is registered as the "rsync" transport' do
    ElectricSheep::Agents::Register.transport('rsync').must_equal subject
  end
end
