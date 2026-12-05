module ElectricSheep
  module Resources
    # An object (file or directory) stored on an rclone remote.
    class RcloneObject < Resource
      include Extended

      option :remote, required: true
      option :kind

      def initialize(opts = {})
        if (path = opts.delete(:path))
          opts.merge!(normalize_path(path))
        end
        super
      end

      def local?
        false
      end

      def directory?
        kind.to_s == 'directory'
      end

      def file?
        !directory?
      end

      def to_location
        Metadata::Pipe::Location.new(
          "#{remote}:#{parent}", nil, :remote
        )
      end
    end
  end
end
