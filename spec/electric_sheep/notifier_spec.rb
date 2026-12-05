require 'spec_helper'

describe ElectricSheep::Notifier do
  NotifierKlazz = Class.new do
    include ElectricSheep::Notifier
  end

  describe NotifierKlazz do
    it 'makes initialization options available' do
      notifier = subject.new(job = mock, hosts = mock, logger = mock, mock)
      notifier.logger.must_equal logger
      notifier.job.must_equal job
      notifier.hosts.must_equal hosts
    end
  end

  describe 'conditions' do
    let(:klazz) do
      Class.new do
        include ElectricSheep::Notifier
        attr_reader :sent

        def notify!
          @sent = true
        end
      end
    end
    let(:hosts) { ElectricSheep::Metadata::Hosts.new }
    let(:config) { ElectricSheep::Config.new }

    def notify_with(on, status, previous = nil)
      job = mock
      job.stubs(failed?: status == :failed, successful?: status == :success,
                status: status, id: 'a-job')
      ElectricSheep::Notifiers::StatusStore.any_instance.stubs(:read)
                                           .returns(previous)
      metadata = ElectricSheep::Metadata::Notifier.new(config, on: on)
      klazz.new(job, hosts, mock, metadata).tap(&:notify!).sent
    end

    it 'always notifies by default' do
      notify_with(nil, :failed).must_equal true
      notify_with(:always, :success).must_equal true
    end

    it 'notifies on failure only' do
      notify_with(:failure, :failed).must_equal true
      notify_with('failure', :success).must_be_nil
    end

    it 'notifies on success only' do
      notify_with(:success, :success).must_equal true
      notify_with(:success, :failed).must_be_nil
    end

    it 'notifies on change only' do
      notify_with(:change, :success, :failed).must_equal true
      notify_with(:change, :failed, :success).must_equal true
      notify_with(:change, :success, :success).must_be_nil
    end

    it 'notifies on first run' do
      notify_with(:change, :success, nil).must_equal true
    end
  end
end
