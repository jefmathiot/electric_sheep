require 'json'

module ElectricSheep
  module Notifiers
    # POSTs a JSON payload to an HTTP(S) endpoint.
    #
    #   notify via: 'webhook', url: 'https://hooks.example.com/x',
    #          format: 'slack', on: :failure
    #
    # Formats: generic (full JSON, default), slack (also Mattermost, Google
    # Chat, Rocket.Chat), discord, teams.
    class Webhook
      include Notifier
      include Http

      FORMATS = %w[generic slack discord teams].freeze

      register as: 'webhook'

      option :url, required: true
      option :format, default: 'generic'
      option :headers
      option :timeout, default: Http::DEFAULT_TIMEOUT

      def notify!
        http_request :post, option(:url),
                     headers: { 'Content-Type' => 'application/json' }
                       .merge(decrypted_hash(option(:headers))),
                     body: JSON.generate(payload)
      end

      def payload
        case (option(:format) || 'generic').to_s
        when 'slack' then { text: text }
        when 'discord' then { content: text }
        when 'teams' then { '@type' => 'MessageCard',
                            '@context' => 'https://schema.org/extensions',
                            summary: text, text: text }
        when 'generic' then generic_payload
        else raise "Unknown webhook format \"#{option(:format)}\""
        end
      end

      protected

      def generic_payload
        {
          job: job.id, description: job.description, status: status_name,
          started_at: started_at, duration: job.execution_time,
          hostname: hostname, version: ElectricSheep::VERSION,
          text: text, product: product
        }.compact
      end

      def status_name
        job.successful? ? 'success' : 'failed'
      end

      def started_at
        return unless job.execution_time

        (Time.now.utc - job.execution_time).iso8601
      end

      def hostname
        hosts.localhost.hostname
      end

      def text
        verb = job.successful? ? 'completed successfully' : 'FAILED'
        line = "Backup #{verb}: #{job.name} on #{hostname}"
        line += format(' in %.1f seconds', job.execution_time) if job.execution_time
        line
      end

      def product
        resource = job.last_product
        return unless resource

        {
          name: (resource.name if resource.respond_to?(:name)),
          size: resource.stat.size
        }.compact.presence
      rescue StandardError
        nil
      end
    end
  end
end
