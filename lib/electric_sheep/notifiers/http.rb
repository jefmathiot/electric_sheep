require 'net/http'
require 'uri'

module ElectricSheep
  module Notifiers
    # Minimal HTTP client shared by the webhook and ping notifiers.
    module Http
      DEFAULT_TIMEOUT = 10

      protected

      def http_request(method, url, headers: {}, body: nil)
        uri = URI.parse(url.to_s)
        unless uri.is_a?(URI::HTTP) && uri.host
          raise "Invalid URL for #{self.class.name.demodulize.underscore} " \
                'notifier (expected http or https)'
        end
        response = start_http(uri) do |http|
          http.request(build_request(method, uri, headers, body))
        end
        ensure_success(response)
        response
      end

      def http_timeout
        (option(:timeout) || DEFAULT_TIMEOUT).to_f
      end

      def decrypted_hash(hash)
        (hash || {}).each_with_object({}) do |(k, v), h|
          h[k.to_s] = v.respond_to?(:decrypt) ? v.decrypt : v
        end
      end

      private

      def start_http(uri, &block)
        timeout = http_timeout
        Net::HTTP.start(uri.host, uri.port,
                        use_ssl: uri.scheme == 'https',
                        open_timeout: timeout, read_timeout: timeout,
                        write_timeout: timeout, &block)
      end

      def build_request(method, uri, headers, body)
        klass = Net::HTTP.const_get(method.to_s.capitalize)
        klass.new(uri.request_uri).tap do |req|
          headers.each { |k, v| req[k.to_s] = v.to_s }
          req.body = body if body
        end
      end

      def ensure_success(response)
        return if response.is_a?(Net::HTTPSuccess)

        raise "#{self.class.name.demodulize} notifier received HTTP " \
              "#{response.code} from the remote endpoint"
      end
    end
  end
end
