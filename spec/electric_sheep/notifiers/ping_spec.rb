require 'spec_helper'

describe ElectricSheep::Notifiers::Ping do
  include Support::Options

  let(:config) { ElectricSheep::Config.new }
  let(:status) { :success }
  let(:job) do
    ElectricSheep::Metadata::Job.new(config, id: 'some-job').tap do |j|
      j.stubs(:status).returns(status)
    end
  end
  let(:options) { { url: 'https://hc-ping.com/uuid' } }
  let(:agent_metadata) do
    ElectricSheep::Metadata::Notifier.new(config,
                                          { agent: 'ping' }.merge(options))
  end
  let(:notifier) do
    subject.new(job, ElectricSheep::Metadata::Hosts.new, mock, agent_metadata)
  end

  def expects_get(path, timeout = 10.0)
    http = mock
    Net::HTTP.expects(:start)
             .with('hc-ping.com', 443, use_ssl: true, open_timeout: timeout,
                                       read_timeout: timeout,
                                       write_timeout: timeout)
             .yields(http).returns(Net::HTTPOK.new('1.1', '200', 'OK'))
    http.expects(:request).with do |req|
      req.is_a?(Net::HTTP::Get) && req.path == path && req.body.nil?
    end
  end

  it 'is registered' do
    ElectricSheep::Agents::Register.notifier('ping').must_equal subject
  end

  it do
    defines_options :url, :failure_url, :timeout
  end

  it 'requires a url' do
    expects_validation_error(
      ElectricSheep::Metadata::Notifier.new(config, agent: 'ping'),
      :url, 'Option url is required'
    )
  end

  it 'pings the url on success' do
    expects_get('/uuid')
    notifier.notify!
  end

  describe 'on failure' do
    let(:status) { :failed }

    it 'pings url/fail' do
      expects_get('/uuid/fail')
      notifier.notify!
    end

    describe 'with a trailing slash and a timeout' do
      let(:options) { { url: 'https://hc-ping.com/uuid/', timeout: 2 } }

      it 'does not double the slash' do
        expects_get('/uuid/fail', 2.0)
        notifier.notify!
      end
    end

    describe 'with a failure_url' do
      let(:options) do
        { url: 'https://hc-ping.com/uuid',
          failure_url: 'https://hc-ping.com/other?status=down' }
      end

      it 'uses it instead' do
        expects_get('/other?status=down')
        notifier.notify!
      end
    end
  end

  it 'supports encrypted urls' do
    enc = mock.tap { |m| m.expects(:decrypt).returns('https://hc-ping.com/s') }
    options[:url] = enc
    expects_get('/s')
    notifier.notify!
  end

  it 'raises on non 2xx responses' do
    Net::HTTP.stubs(:start).returns(Net::HTTPNotFound.new('1.1', '404', 'x'))
    err = -> { notifier.notify! }.must_raise RuntimeError
    err.message.must_match(/404/)
  end
end
