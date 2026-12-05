module ElectricSheep
  module Transports
    class Rclone
      include Transport

      register as: 'rclone'
      requires_tools 'rclone', package: 'rclone'

      # Path to the rclone configuration file (--config)
      option :config
      # Extra rclone flags, an array of strings (each one is shell-escaped)
      option :flags

      def remote_interactor
        @remote_interactor ||= Interactors::RcloneInteractor.new(
          local_interactor,
          # Metadata::Configured#config is the global configuration
          config: @metadata.option(:config),
          flags: @metadata.option(:flags)
        )
      end

      def remote_resource
        remote, parent = option(:to).split(':', 2)
        Resources::RcloneObject.new(
          remote: remote, parent: parent.presence,
          basename: input.basename, extension: input_extension,
          kind: input.directory? ? 'directory' : 'file'
        ).tap { |resource| resource.timestamp!(input) }
      end

      def input_extension
        input.extension if input.respond_to?(:extension)
      end

      def retention_directory(interactor)
        return super if output.local?

        "#{output.remote}:#{output.parent}"
      end

      def local_resource
        if input.directory?
          directory_resource host('localhost')
        else
          file_resource host('localhost')
        end
      end
    end
  end
end
