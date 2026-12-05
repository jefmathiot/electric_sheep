module ElectricSheep
  module Retention
    # Applies a retention policy to the siblings of an artifact, using an
    # interactor implementing list_files and delete_entry!. A failure is
    # logged as a warning and never raised: the transfer itself succeeded.
    class Pruner
      def initialize(interactor, directory, resource, keep, logger)
        @interactor = interactor
        @directory = directory
        @resource = resource
        @keep = keep
        @logger = logger
      end

      def run!
        names = @interactor.list_files(@directory) | [@resource.name]
        entries = Retention.siblings(names, @resource.basename,
                                     @resource.extension)
        deletions = Policy.new(@keep).select_deletions(entries,
                                                       [@resource.name])
        delete_all!(deletions)
      rescue StandardError => e
        @logger.warn "Unable to apply the retention policy: #{e.message}"
      end

      private

      def delete_all!(names)
        deleted = names.count { |name| delete!(name) }
        @logger.info "Retention: deleted #{deleted} of #{names.size} " \
                     "expired #{@resource.basename} backup(s) in #{@directory}"
      end

      def delete!(name)
        @interactor.delete_entry!(@directory, name)
        @logger.info "Retention: deleted #{name} from #{@directory}"
        true
      rescue StandardError => e
        @logger.warn "Retention: unable to delete #{name}: #{e.message}"
        false
      end
    end
  end
end
