require 'spec_helper'
require 'fileutils'

describe ElectricSheep::Transports::S3 do
  include Support::Transport

  it do
    defines_options :access_key_id, :secret_key, :region, :endpoint,
                    :path_style
  end

  let(:s3) { subject.new(job, logger, hosts, resource, agent_metadata) }

  it 'should have registered as the "s3" transport' do
    ElectricSheep::Agents::Register.transport('s3').must_equal subject
  end

  describe 'creating an S3 interactor' do
    before do
      agent_metadata.expects(:access_key_id).returns('ABCD')
      agent_metadata.expects(:secret_key).returns('secret')
      agent_metadata.stubs(:endpoint).returns(nil)
      agent_metadata.stubs(:path_style).returns(nil)
    end

    it 'creates an S3 interactor with the default S3 region' do
      agent_metadata.expects(:region).returns(nil)
      interactor = s3.remote_interactor
      interactor.must_be_instance_of ElectricSheep::Transports::S3::S3Interactor
      # Good enough...
      interactor.instance_variable_get(:@region).must_equal 'us-east-1'
    end

    it 'uses the provided S3 region' do
      agent_metadata.expects(:region).returns('eu-central-1')
      s3.remote_interactor.instance_variable_get(:@region)
        .must_equal 'eu-central-1'
    end
  end

  describe 'connection options' do
    def conn_options(endpoint: nil, path_style: nil, env: nil)
      agent_metadata.stubs(:access_key_id).returns('ABCD')
      agent_metadata.stubs(:secret_key).returns('secret')
      agent_metadata.stubs(:region).returns('fr-par')
      agent_metadata.stubs(:endpoint).returns(endpoint)
      agent_metadata.stubs(:path_style).returns(path_style)
      old = ENV['ELECTRIC_SHEEP_ENV']
      ENV['ELECTRIC_SHEEP_ENV'] = env
      s3.remote_interactor.send(:conn_options)
    ensure
      ENV['ELECTRIC_SHEEP_ENV'] = old
    end

    it 'targets AWS without endpoint nor path style' do
      conn_options.must_equal(
        provider: 'AWS', aws_access_key_id: 'ABCD',
        aws_secret_access_key: 'secret', region: 'fr-par'
      )
    end

    it 'passes the endpoint with path style by default' do
      opts = conn_options(endpoint: 'http://minio:9000')
      opts[:endpoint].must_equal 'http://minio:9000'
      opts[:path_style].must_equal true
      opts[:region].must_equal 'fr-par'
    end

    it 'honors an explicit path_style: false' do
      conn_options(endpoint: 'https://s3.example.com', path_style: false)[:path_style]
        .must_equal false
    end

    it 'honors an explicit path_style: true' do
      conn_options(endpoint: 'https://s3.example.com', path_style: true)[:path_style]
        .must_equal true
    end

    it 'treats a blank endpoint as no endpoint' do
      conn_options(endpoint: '').key?(:endpoint).must_equal false
    end

    it 'uses the local provider in test without endpoint' do
      conn_options(env: 'test')[:provider].must_equal 'local'
    end

    it 'bypasses the local provider in test with an endpoint' do
      conn_options(endpoint: 'http://minio:9000', env: 'test')[:provider]
        .must_equal 'AWS'
    end
  end

  describe 'creating an S3 object' do
    def ensure_s3_object_created(endpoint = nil)
      resource.stubs(:basename).returns('file')
      resource.stubs(:extension).returns('.ext')
      resource.stubs(:timestamp?).returns(false)
      agent_metadata.stubs(:to).returns('bucket/path/to')
      agent_metadata.stubs(:endpoint).returns(endpoint)
      resource = s3.remote_resource
      resource.must_be_instance_of ElectricSheep::Resources::S3Object
      resource.bucket.must_equal 'bucket'
      resource.path.must_match(%r{^path\/to\/file-\d{8}-\d{6}\.ext})
      resource
    end

    it 'uses the default S3 region' do
      agent_metadata.stubs(:region).returns nil
      ensure_s3_object_created.region.must_equal 'us-east-1'
    end

    it 'uses the provided S3 region' do
      agent_metadata.stubs(:region).returns('eu-central-1')
      ensure_s3_object_created.region.must_equal 'eu-central-1'
    end

    it 'keeps the endpoint' do
      agent_metadata.stubs(:region).returns nil
      ensure_s3_object_created('http://minio:9000').endpoint.must_equal 'http://minio:9000'
    end
  end

  describe ElectricSheep::Transports::S3::S3Interactor do
    let(:interactor) { subject.new('ABCD', 'secret', 'eu-central-1') }

    let(:local_interactor) { mock }

    [:from, :to].each do |m|
      let(m) do
        mock.tap do |resource|
          resource.stubs(:path).returns(m.to_s)
        end
      end
    end

    describe 'disabling test env' do
      before do
        @env = ENV['ELECTRIC_SHEEP_ENV']
        ENV['ELECTRIC_SHEEP_ENV'] = nil
      end

      after do
        ENV['ELECTRIC_SHEEP_ENV'] = @env
      end

      it 'uses AWS options to build a connection' do
        Fog::Storage.expects(:new).with(
          provider: 'AWS', aws_access_key_id: 'ABCD',
          aws_secret_access_key: 'secret', region: 'eu-central-1'
        ).returns(connection = mock)
        interactor.send(:connection).must_equal connection
      end
    end

    describe 'managing entries' do
      let(:files) { mock }
      let(:directories) { stub }

      before do
        connection = stub(directories: directories)
        interactor.stubs(:connection).returns(connection)
        directories.stubs(:get).with('bucket')
                   .returns(stub(files: files))
      end

      def page(keys, truncated: false)
        items = keys.map { |k| stub(key: k) }
        items.define_singleton_method(:is_truncated) { truncated }
        items
      end

      it 'lists the names under the prefix, non recursively' do
        files.expects(:all).with(prefix: 'a/b/', delimiter: '/', marker: nil)
             .returns(page(['a/b/', 'a/b/x.tar', 'a/b/y z', 'a/b/sub/z']))
        interactor.list_files('bucket/a/b').must_equal ['x.tar', 'y z']
      end

      it 'lists the bucket root' do
        files.expects(:all).with(prefix: '', delimiter: '/', marker: nil)
             .returns(page(['x.tar']))
        interactor.list_files('bucket').must_equal ['x.tar']
      end

      it 'follows truncated listings' do
        files.expects(:all).with(prefix: '', delimiter: '/', marker: nil)
             .returns(page(['a'], truncated: true))
        files.expects(:all).with(prefix: '', delimiter: '/', marker: 'a')
             .returns(page(['b']))
        interactor.list_files('bucket').must_equal %w[a b]
      end

      it 'returns no names for a missing bucket' do
        directories.stubs(:get).with('nope').returns(nil)
        interactor.list_files('nope/a').must_equal []
      end

      it 'deletes an object by key' do
        files.expects(:head).with('a/b/x.tar').returns(file = mock)
        file.expects(:destroy)
        interactor.delete_entry!('bucket/a/b', 'x.tar')
      end

      it 'tolerates a missing object' do
        files.expects(:head).with('x.tar').returns(nil)
        interactor.delete_entry!('bucket', 'x.tar')
      end

      it 'refuses unsafe entry names' do
        ['', 'a/b'].each do |name|
          proc { interactor.delete_entry!('bucket', name) }
            .must_raise ElectricSheep::SheepException
        end
      end
    end

    describe 'handling multipart upload' do
      let(:source) { mock }

      it 'doesnt split files up to 10 MB' do
        source.stubs(:size).returns(10.megabytes)
        interactor.send(:upload_options, source)[:multipart_chunk_size]
                  .must_be_nil
      end

      it 'split files beyond 10 MB' do
        source.stubs(:size).returns(10.megabytes + 1)
        interactor.send(:upload_options, source)[:multipart_chunk_size]
                  .must_equal 5.megabytes
      end

      it 'selects the smallest chunk size available' do
        source.stubs(:size).returns(5.megabytes * 10_001)
        interactor.send(:upload_options, source)[:multipart_chunk_size]
                  .must_equal 10.megabytes
      end
    end

    describe 'in the test env' do
      let(:bucket) { 'my-bucket' }

      let(:bucket_path) do
        File.expand_path("#{tmp_directory}/s3/#{bucket}")
      end

      let(:directory_path) do
        "#{bucket_path}/key-prefix"
      end

      let(:tmp_directory) do
        File.expand_path('./tmp')
      end

      let(:working_directory) do
        File.expand_path("#{tmp_directory}/working_dir")
      end

      let(:dummy_content) { 'Do you like your owl ?' }

      def reset_directories(mkdir, *dirs)
        dirs.each do |dir|
          FileUtils.rm_f dir
          FileUtils.mkdir_p dir if mkdir
        end
      end

      before do
        reset_directories true, working_directory, bucket_path
      end

      after do
        reset_directories false, working_directory, bucket_path
      end

      it 'yields in session' do
        yielded = false
        interactor.in_session do
          yielded = true
        end
        yielded.must_equal true
      end

      def dummy(dir, path)
        File.join(dir, path).tap do |p|
          File.open(p, 'w') { |f| f.write dummy_content }
        end
      end

      def ensure_transfer(action, from_dir, to_dir, expanded_dir,
                          local_resource)
        dummy(from_dir, from.path)
        local_interactor.expects(:expand_path).with(local_resource.path)
                        .returns(File.join(expanded_dir, local_resource.path))
        interactor.send action, from, to, local_interactor
        File.read(File.join(to_dir, to.path)).must_equal dummy_content
      end

      it 'downloads a file from the remote bucket' do
        from.stubs(:bucket).returns(bucket)
        ensure_transfer(:download!, bucket_path, working_directory,
                        working_directory, to)
      end

      it 'uploads a file to the remote bucket' do
        to.stubs(:bucket).returns(bucket)
        ensure_transfer(:upload!, tmp_directory, bucket_path, tmp_directory,
                        from)
      end

      it 'uses the upload options' do
        "#{working_directory}/dummy.file".tap do |path|
          local_interactor.stubs(:expand_path).returns(path)
          FileUtils.touch(path)
        end
        interactor.expects(:remote_files).with(to).returns(files = mock)
        interactor.expects(:upload_options).with(kind_of(File))
                  .returns(an_option: 'a_value')
        files.expects(:create).with(has_entry(:an_option, 'a_value'))
        interactor.upload!(from, to, local_interactor)
      end

      describe 'with a file in the remote bucket' do
        let(:source) { dummy(bucket_path, from.path) }

        before do
          source
          from.stubs(:bucket).returns(bucket)
        end

        it 'removes the file from the remote bucket' do
          interactor.delete!(from)
          File.exist?(source).must_equal false
        end

        it 'stats the remote file' do
          interactor.expects(:remote_files).with(from).returns(files = mock)
          files.expects(:head).returns(file = mock)
          file.expects(:content_length).returns(22)
          interactor.stat(from).must_equal dummy_content.length
        end
      end
    end
  end
end
