module ElectricSheep
  module Notifier
    extend ActiveSupport::Concern
    include Agent

    attr_reader :job, :hosts

    # Wraps the notifier's notify! to honor the `on` condition declared in
    # Metadata::Notifier (shared by all notifiers).
    module Condition
      def notify!
        return unless notify?

        super
      end
    end

    included do
      prepend Condition
    end

    def initialize(job, hosts, logger, metadata)
      @job = job
      @logger = logger
      @metadata = metadata
      @hosts = hosts
    end

    def notify?
      case @metadata.condition
      when :failure then job.failed?
      when :success then job.successful?
      when :change then changed?
      else true
      end
    end

    protected

    def changed?
      previous = Notifiers::StatusStore.new(hosts.localhost, job).read
      previous.nil? || previous != job.status
    end

    module ClassMethods
      def register(options = {})
        ElectricSheep::Agents::Register.register(options.merge(notifier: self))
      end
    end
  end
end
