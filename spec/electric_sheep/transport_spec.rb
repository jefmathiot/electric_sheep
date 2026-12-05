require 'spec_helper'

describe ElectricSheep::Transport do
  let(:job) { ElectricSheep::Metadata::Job.new(id: 'some-job') }

  let(:hosts) { ElectricSheep::Metadata::Hosts.new }

  let(:transport) { subject.new(job, logger, hosts, resource, agent_metadata) }

  [:local_interactor, :logger, :agent_metadata].each do |m|
    let(m) { mock }
  end

  let(:seq) { sequence('run') }

  let(:resource) do
    mock.tap do |resource|
      resource.stubs(:name).returns('resource.name')
      resource.stubs(:type).returns(:file)
    end
  end

  let(:remote_host) do
    mock.tap do |resource|
      resource.stubs(:local?).returns(false)
    end
  end

  let(:localhost) { ElectricSheep::Metadata::Hosts.new.localhost }

  class InteractorKlazz
    def in_session(&_block)
      yield
    end
  end

  module RemoteInteractor
    def remote_interactor
      @remote_interactor ||= InteractorKlazz.new
    end
  end

  module RemoteResource
    def remote_resource
      @remote_resource ||= Object.new
    end
  end

  NoRemoteResourceTransportKlazz = Class.new do
    include ElectricSheep::Transport
    include RemoteInteractor
    def self.required_method
      'remote_resource'
    end
  end

  NoRemoteInteractorTransportKlazz = Class.new do
    include ElectricSheep::Transport
    include RemoteResource
    def self.required_method
      'remote_interactor'
    end
  end

  TransportKlazz = Class.new do
    include ElectricSheep::Transport
    include RemoteInteractor
    include RemoteResource

    attr_reader :done
  end

  describe TransportKlazz do
    describe 'trying to stat a resource' do
      let(:interactor) { mock }

      it 'stats the resource using the interactor' do
        interactor.expects(:stat).with(resource).returns(1024)
        resource.expects(:stat!).with(1024)
        transport.send(:stat!, resource, interactor)
      end
      it 'rescues interactor failure' do
        logger
          .expects(:warn)
          .with('Unable to stat resource of type file: Exception')
        interactor.expects(:stat).with(resource).raises('Exception')
        transport.send(:stat!, resource, interactor)
      end
    end
  end

  describe 'with a local interactor' do
    before do
      ElectricSheep::Interactors::ShellInteractor.expects(:new).with(
        hosts.localhost, job, logger
      ).returns(local_interactor)
      local_interactor.expects(:in_session).in_sequence(seq).yields
      hosts.stubs(:get).with('localhost').returns(localhost)
      agent_metadata.stubs(:agent).returns('airplane')
      agent_metadata.stubs(:keep).returns(nil)
    end

    [NoRemoteResourceTransportKlazz, NoRemoteInteractorTransportKlazz]
      .each do |klazz|
      describe klazz do
        it 'complains remote_interactor is not implemented' do
          agent_metadata.stubs(:to).returns('some-host')
          agent_metadata.stubs(:action).returns('copy')
          resource.stubs(:local?).returns(true)
          logger.stubs(:info)
          transport.stubs(:stat!)
          ex = -> { transport.run! }.must_raise RuntimeError
          ex.message.must_equal 'Not implemented, please define ' \
            "#{klazz}##{klazz.required_method}"
        end
      end
    end

    describe TransportKlazz do
      { move: 'Moving', copy: 'Copying' }.each do |action, msg|
        def expects_delete(interactor, action)
          return false if action == :copy
          interactor
            .expects(:delete!).in_sequence(seq)
            .with(resource)
          resource.expects(:transient!).in_sequence(seq)
        end

        def ensure_done(input, output, action)
          expected = (action == :copy ? input : output)
          transport.run!.must_equal output
          transport.output.must_equal output
          transport.product.must_equal expected
        end

        describe "#{msg.downcase} a resource" do
          before do
            transport.remote_interactor
                     .expects(:in_session).in_sequence(seq)
                     .yields
            agent_metadata.stubs(:action).returns(action)
          end

          it 'transfers from local to remote' do
            agent_metadata.stubs(:to).returns('some-host')
            resource.stubs(:local?).returns(true)
            transport.remote_resource.stubs(:local?).returns(false)
            logger.expects(:info).in_sequence(seq)
                  .with("#{msg} resource.name to some-host using airplane")
            transport.expects(:stat!).in_sequence(seq)
                     .with(resource, local_interactor)
            transport
              .remote_interactor
              .expects(:upload!).in_sequence(seq)
              .with(resource, transport.remote_resource, local_interactor)
            expects_delete(local_interactor, action)
            transport
              .expects(:stat!).in_sequence(seq)
              .with(transport.remote_resource, transport.remote_interactor)
            ensure_done(resource, transport.remote_resource, action)
          end

          it 'transfers from remote to local' do
            agent_metadata.stubs(:to).returns('localhost')
            resource.stubs(:local?).returns(false)
            transport.expects(:file_resource).with(localhost)
                     .returns(output = mock)
            output.stubs(:local?).returns(true)
            logger
              .expects(:info).in_sequence(seq)
              .with("#{msg} resource.name to localhost using airplane")
            transport.expects(:stat!).in_sequence(seq)
                     .with(resource, transport.remote_interactor)
            transport.remote_interactor
                     .expects(:download!).in_sequence(seq)
                     .with(resource, output, local_interactor)
            expects_delete(transport.remote_interactor, action)
            transport.expects(:stat!).in_sequence(seq)
                     .with(output, local_interactor)
            ensure_done(resource, output, action)
          end
        end
      end
    end
  end

  describe 'pruning' do
    let(:interactor) { mock }
    let(:output) do
      stub(name: 'db-20240105-101010.tar', basename: 'db',
           extension: '.tar', path: 'backups/db-20240105-101010.tar')
    end
    let(:transport) do
      TransportKlazz.new(job, logger, hosts, resource, agent_metadata)
    end

    before { transport.stubs(:output).returns(output) }

    it 'does nothing without the keep option' do
      agent_metadata.stubs(:keep).returns(nil)
      interactor.expects(:list_files).never
      transport.send(:prune!, interactor)
    end

    it 'deletes the expired siblings in the expanded directory' do
      agent_metadata.stubs(:keep).returns(1)
      interactor.expects(:expand_path).with('backups').returns('/h/backups')
      interactor.expects(:list_files).with('/h/backups').returns(
        ['db-20240101-101010.tar', 'db-20240105-101010.tar',
         'other-20240101-101010.tar', 'db-20240101-101010.tar.gz']
      )
      interactor.expects(:delete_entry!)
                .with('/h/backups', 'db-20240101-101010.tar')
      logger.stubs(:info)
      transport.send(:prune!, interactor)
    end

    it 'warns instead of failing when listing fails' do
      agent_metadata.stubs(:keep).returns(1)
      interactor.stubs(:expand_path).returns('/h')
      interactor.expects(:list_files).raises('boom')
      logger.expects(:warn).with(regexp_matches(/boom/))
      transport.send(:prune!, interactor)
    end

    it 'warns and carries on when a deletion fails' do
      agent_metadata.stubs(:keep).returns(1)
      interactor.stubs(:expand_path).returns('/h')
      interactor.stubs(:list_files).returns(
        ['db-20240101-101010.tar', 'db-20240102-101010.tar']
      )
      interactor.expects(:delete_entry!).twice
                .raises('denied').then.returns(nil)
      logger.stubs(:info)
      logger.expects(:warn).with(regexp_matches(/denied/))
      transport.send(:prune!, interactor)
    end
  end
end
