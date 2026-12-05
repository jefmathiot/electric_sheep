module ElectricSheep
  module Commands
    class AgeEncrypt
      include Command
      include DeleteSource

      register as: 'age_encrypt'
      requires_tools 'age', package: 'age'

      option :recipients
      option :recipients_file
      option :armor

      def perform!
        ensure_recipients!
        logger.info "Encrypting \"#{input.basename}\" with age"
        file_resource(host, extension: appended_extension('.age')).tap do |out|
          encrypt!(out)
        end
      end

      private

      def encrypt!(out)
        input_path = shell.safe(shell.expand_path(input.path))
        shell.exec cmd(input_path, shell.safe(shell.expand_path(out.path)))
        delete_source!(input_path)
      end

      def cmd(input_path, output_path)
        cmd = 'age -e'
        cmd << ' -a' if option(:armor)
        recipients.each { |r| cmd << " -r #{shell.safe(r)}" }
        cmd << " -R #{shell.safe(option(:recipients_file))}" if recipients_file?
        cmd << " -o #{output_path} #{input_path}"
      end

      def recipients
        Array(option(:recipients)).map(&:to_s).reject(&:empty?)
      end

      def recipients_file?
        !option(:recipients_file).to_s.empty?
      end

      def ensure_recipients!
        return if recipients.any? || recipients_file?

        raise SheepException,
              'age_encrypt requires at least one of the "recipients" ' \
              'or "recipients_file" options'
      end
    end
  end
end
