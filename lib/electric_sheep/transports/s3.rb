require 'fog/aws'

module ElectricSheep
  module Transports
    class S3
      include Transport

      register as: 's3'

      option :access_key_id, required: true
      option :secret_key, required: true, secret: true
      option :region
      option :endpoint
      option :path_style

      DEFAULT_REGION = 'us-east-1'.freeze

      def remote_interactor
        @remote_interactor ||= S3Interactor.new(
          option(:access_key_id),
          option(:secret_key),
          option(:region) || DEFAULT_REGION,
          endpoint: endpoint, path_style: path_style?
        )
      end

      def remote_resource
        with_directory do |bucket, prefix|
          Resources::S3Object
            .new(bucket: bucket, parent: prefix,
                 basename: input.basename,
                 extension: input.extension,
                 region: option(:region) || DEFAULT_REGION,
                 endpoint: endpoint).tap do |resource|
            resource.timestamp!(input)
          end
        end
      end

      def local_resource
        file_resource host('localhost')
      end

      protected

      def endpoint
        option(:endpoint).presence
      end

      # Path-style requests ("https://host/bucket/key") are accepted by
      # (nearly) every S3-compatible service, whereas AWS uses virtual-hosted
      # style. An explicit option always wins.
      def path_style?
        explicit = option(:path_style)
        return !endpoint.nil? if explicit.nil?

        explicit ? true : false
      end

      def retention_directory(interactor)
        return super if output.local?

        [output.bucket, output.parent].compact.join('/')
      end

      def with_directory(&_)
        paths = option(:to).split('/')
        bucket = paths.shift
        yield bucket, paths.empty? ? nil : paths.join('/')
      end

      # Key listing helpers of the S3 interactor
      module Listing
        private

        def split_directory(directory)
          bucket, prefix = directory.split('/', 2)
          [bucket, prefix.present? ? "#{prefix.chomp('/')}/" : '']
        end

        def list_keys(files, prefix)
          keys = []
          marker = nil
          loop do
            page = list_page(files, prefix, marker)
            keys.concat(page.map(&:key))
            break unless page.respond_to?(:is_truncated) && page.is_truncated

            marker = page.last.key
          end
          keys
        end

        def list_page(files, prefix, marker)
          # The local provider (tests) lists everything and takes no options
          opts = { prefix: prefix, delimiter: '/', marker: marker }
          files.method(:all).arity.zero? ? files.all : files.all(**opts)
        end
      end

      class S3Interactor
        include Listing

        def initialize(access_key_id, secret_key, region,
                       endpoint: nil, path_style: false)
          @access_key_id = access_key_id
          @secret_key = secret_key
          @region = region
          @endpoint = endpoint
          @path_style = path_style
        end

        def in_session(&_)
          # S3 is stateless
          yield
        end

        def download!(from, to, local)
          path = local.expand_path(to.path)
          File.open(path, 'w') do |f|
            remote_file(from) do |chunk, _remaining, _total|
              f.write(chunk)
            end
          end
        end

        def upload!(from, to, local)
          source = File.new(local.expand_path(from.path))
          options = { key: to.path, body: source }.merge(upload_options(source))
          remote_files(to).create(options)
        end

        def delete!(resource)
          remote_file(resource).destroy
        end

        def stat(resource)
          remote_file_length(resource)
        end

        # Names of the objects directly under "bucket/prefix" (the keys
        # are listed with the "/" delimiter, nothing is listed recursively).
        def list_files(directory)
          bucket, prefix = split_directory(directory)
          files = remote_directory(bucket)&.files
          return [] unless files

          list_keys(files, prefix).filter_map do |key|
            name = key.delete_prefix(prefix) if key.start_with?(prefix)
            name unless name.blank? || name.include?('/')
          end
        end

        def delete_entry!(directory, name)
          raise SheepException, "Invalid entry name \"#{name}\"" unless name.present? && !name.include?('/')

          bucket, prefix = split_directory(directory)
          remote_directory(bucket).files.head("#{prefix}#{name}")&.destroy
        end

        private

        def connection
          @connection ||= Fog::Storage.new conn_options
        end

        def conn_options
          # TODO: Move somewhere else ?
          # An explicit endpoint always reaches the real (S3-compatible) service
          if ENV['ELECTRIC_SHEEP_ENV'] == 'test' && @endpoint.nil?
            require 'fog/local'
            local_root = File.basename(Dir.pwd) == 'tmp' ? './s3' : './tmp/s3'
            { provider: 'local', local_root: local_root,
              endpoint: 'http://s3.amazonaws.com' }
          else
            aws_options
          end
        end

        # fog-aws parses the endpoint URL (scheme, host, port) by itself and
        # does not use streaming chunked SigV4 uploads by default, which
        # some providers (R2, B2...) reject.
        def aws_options
          opts = { provider: 'AWS', aws_access_key_id: @access_key_id,
                   aws_secret_access_key: @secret_key, region: @region }
          return opts unless @endpoint

          opts.merge(endpoint: @endpoint, path_style: @path_style)
        end

        def remote_head(resource)
          remote_files(resource).head(key(resource))
        end

        def remote_directory(bucket)
          connection.directories.get(bucket)
        end

        def remote_files(resource)
          remote_directory(resource.bucket).files
        end

        def remote_file(resource, &block)
          remote_files(resource).get(key(resource), &block)
        end

        def remote_file_length(resource)
          file = remote_head(resource)
          file.content_length
        end

        def key(resource)
          resource.path
        end

        def upload_options(file)
          {}.tap do |opts|
            if file.size > 10.megabytes
              # Try to use small chunks to reduce memory consumption
              chunk = [5, 10, 20, 30, 40, 50, 100, 200, 300, 500].find do |size|
                # S3 hard-limit: 10000 chunks
                size.megabytes * 10_000 >= file.size
              end
              opts[:multipart_chunk_size] = chunk.megabytes
            end
          end
        end
      end
    end
  end
end
