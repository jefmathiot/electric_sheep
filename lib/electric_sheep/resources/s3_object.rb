module ElectricSheep
  module Resources
    class S3Object < Resource
      include Extended

      option :directory
      option :bucket, required: true
      option :region
      option :endpoint

      def initialize(opts = {})
        if (path = opts.delete(:path))
          opts.merge!(normalize_path(path))
        end
        super
      end

      def local?
        false
      end

      def to_location
        Metadata::Pipe::Location.new(
          [bucket, directory].compact.join('/'), place, :bucket
        )
      end

      private

      def place
        return region if endpoint.blank?

        URI.parse(endpoint.to_s).host || endpoint
      rescue URI::InvalidURIError
        endpoint
      end
    end
  end
end
