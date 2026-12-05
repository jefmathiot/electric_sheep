module ElectricSheep
  module Notifiers
    # "Dead man's switch" for healthchecks.io, Uptime Kuma (push monitors),
    # Cronitor and similar services: GETs `url` on success and
    # `url`/fail (or `failure_url`) on failure.
    #
    # `on:` should normally stay :always (the default): the monitor must be
    # pinged at every run so that it can detect both explicit failures and
    # missing pings. Restricting it to :failure would starve the monitor
    # of success pings and it would raise a false alarm; restricting it to
    # :success would hide failures that the service could report right away.
    #
    # No job details are sent in the URL.
    class Ping
      include Notifier
      include Http

      register as: 'ping'

      option :url, required: true
      option :failure_url
      option :timeout, default: Http::DEFAULT_TIMEOUT

      def notify!
        http_request :get, target_url
      end

      protected

      def target_url
        return option(:url) if job.successful?

        option(:failure_url) || "#{option(:url).to_s.chomp('/')}/fail"
      end
    end
  end
end
