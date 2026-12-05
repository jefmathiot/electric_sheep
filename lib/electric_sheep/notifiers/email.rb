require 'mail'
require 'premailer'

module ElectricSheep
  module Notifiers
    class Email
      include Notifier

      register as: 'email'

      option :from, required: true
      option :to, required: true
      # Delivery method
      option :using, required: true
      # Delivery options
      option :with

      def notify!
        msg = Mail.new
        msg.from option(:from)
        msg.to option(:to)
        msg.subject subject
        body = html_body(msg)
        msg.html_part = Mail::Part.new.tap do |part|
          part.content_type 'text/html; charset=UTF-8'
          part.body body
        end
        deliver(msg)
      end

      protected

      def subject
        if job.successful?
          "Backup successful: #{job.name}"
        else
          "BACKUP FAILED: #{job.name}"
        end
      end

      def html_body(msg)
        preflight Template.new('email.html')
          .render job: job,
                  asset_resolver: inline_assets(msg),
                  time: Time.now.getlocal,
                  timezone: Time.now.getlocal.zone,
                  hostname: `hostname`.chomp
      end

      def preflight(body)
        Premailer.new(body, with_html_string: true).to_inline_css
      end

      def deliver(msg)
        # Mail expects option keys as symbols
        msg.delivery_method option(:using), handle_options(option(:with))
        msg.deliver
      end

      # Embed images as inline attachments (Content-ID) so that the
      # notification does not depend on any external web server.
      def inline_assets(msg)
        lambda do |path|
          name = path.tr('/', '-')
          msg.attachments.inline[name] = File.binread(asset_path(path)) unless msg.attachments[name]
          msg.attachments[name].url
        end
      end

      def asset_path(path)
        File.join(ElectricSheep.template_path, 'email', path)
      end

      def handle_options(options)
        return unless options
        options.each_with_object({}) do |(k, v), h|
          v = v.decrypt if v.respond_to?(:decrypt)
          h[k.to_sym] = v
        end
      end
    end
  end
end
