require 'spec_helper'
require 'socket'

describe ElectricSheep::Notifiers::Webhook do
  include Support::Options

  let(:config) { ElectricSheep::Config.new }
  let(:resource) do
    ElectricSheep::Resources::File.new(basename: 'dump', parent: '/tmp')
                                  .stat!(2048)
  end
  let(:status) { :success }
  let(:job) do
    ElectricSheep::Metadata::Job.new(config, id: 'some-job',
                                             description: 'Some job').tap do |j|
      j.stubs(:status).returns(status)
      j.stubs(:execution_time).returns(12.5)
      j.stubs(:last_product).returns(resource)
    end
  end
  let(:hosts) { ElectricSheep::Metadata::Hosts.new }
  let(:options) { { url: 'http://localhost:9/hook' } }
  let(:agent_metadata) do
    ElectricSheep::Metadata::Notifier.new(config,
                                          { agent: 'webhook' }.merge(options))
  end
  let(:notifier) { subject.new(job, hosts, mock, agent_metadata) }

  before { hosts.localhost.stubs(:hostname).returns('backup-box') }

  it 'is registered' do
    ElectricSheep::Agents::Register.notifier('webhook').must_equal subject
  end

  it do
    defines_options :url, :format, :headers, :timeout
  end

  it 'requires a url' do
    expects_validation_error(
      ElectricSheep::Metadata::Notifier.new(config, agent: 'webhook'),
      :url, 'Option url is required'
    )
  end

  describe 'payload' do
    it 'builds the generic payload' do
      p = notifier.payload
      p[:job].must_equal 'some-job'
      p[:description].must_equal 'Some job'
      p[:status].must_equal 'success'
      p[:duration].must_equal 12.5
      p[:hostname].must_equal 'backup-box'
      p[:version].must_equal ElectricSheep::VERSION
      p[:started_at].must_match(/\A\d{4}-\d\d-\d\dT/)
      p[:text].must_equal 'Backup completed successfully: Some job (some-job)' \
                          ' on backup-box in 12.5 seconds'
      p[:product].must_equal(name: 'dump', size: 2048)
    end

    describe 'on failure' do
      let(:status) { :failed }

      it 'reports failed' do
        notifier.payload[:status].must_equal 'failed'
        notifier.payload[:text].must_match(/FAILED: Some job/)
      end
    end

    it 'omits the product when unavailable' do
      job.stubs(:last_product).returns(nil)
      notifier.payload.key?(:product).must_equal false
    end

    describe 'slack format' do
      let(:options) { { url: 'http://x/', format: 'slack' } }

      it { notifier.payload.keys.must_equal [:text] }
    end

    describe 'discord format' do
      let(:options) { { url: 'http://x/', format: :discord } }

      it { notifier.payload.keys.must_equal [:content] }
    end

    describe 'teams format' do
      let(:options) { { url: 'http://x/', format: 'teams' } }

      it 'is a minimal message card' do
        notifier.payload['@type'].must_equal 'MessageCard'
        notifier.payload[:text].must_match(/Some job/)
      end
    end

    describe 'unknown format' do
      let(:options) { { url: 'http://x/', format: 'nope' } }

      it { -> { notifier.payload }.must_raise RuntimeError }
    end
  end

  describe 'HTTP request' do
    let(:encrypted) { stub(decrypt: 'secret') }
    let(:options) do
      { url: 'https://hooks.example.com/a?b=1', timeout: 3,
        headers: { 'X-Token' => encrypted, 'X-Other' => 'v' } }
    end

    it 'posts JSON over https with decrypted headers' do
      http = mock
      Net::HTTP.expects(:start)
               .with('hooks.example.com', 443, use_ssl: true, open_timeout: 3.0,
                                               read_timeout: 3.0,
                                               write_timeout: 3.0)
               .yields(http).returns(Net::HTTPOK.new('1.1', '200', 'OK'))
      http.expects(:request).with do |req|
        req.is_a?(Net::HTTP::Post) && req.path == '/a?b=1' &&
          req['X-Token'] == 'secret' && req['X-Other'] == 'v' &&
          req['Content-Type'] == 'application/json' &&
          JSON.parse(req.body)['job'] == 'some-job'
      end.returns(Net::HTTPOK.new('1.1', '200', 'OK'))
      notifier.notify!
    end

    it 'raises on non 2xx responses' do
      Net::HTTP.stubs(:start).returns(Net::HTTPInternalServerError
                                        .new('1.1', '500', 'err'))
      err = -> { notifier.notify! }.must_raise RuntimeError
      err.message.must_match(/500/)
    end

    describe 'with an invalid url' do
      let(:options) { { url: 'ftp://nope' } }

      it { -> { notifier.notify! }.must_raise RuntimeError }
    end
  end

  it 'delivers to a real local server' do
    server = TCPServer.new('127.0.0.1', 0)
    received = nil
    thread = Thread.new do
      client = server.accept
      head = +''
      head << client.gets until head.end_with?("\r\n\r\n")
      length = head[/content-length: (\d+)/i, 1].to_i
      received = [head, client.read(length)]
      client.write "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n" \
                   "Connection: close\r\n\r\n"
      client.close
    end
    options[:url] = "http://127.0.0.1:#{server.addr[1]}/hook"
    notifier.notify!
    thread.join(5)
    received[0].must_match(%r{\APOST /hook HTTP/1\.1})
    JSON.parse(received[1])['status'].must_equal 'success'
  ensure
    server&.close
  end
end
