module ElectricSheep
  module Transports
    class Rsync
      include Transport

      register as: 'rsync'
      # Local binary, and the remote end of the SSH transfer
      requires_tools 'rsync', package: 'rsync'
      requires_tools 'ssh', package: 'openssh-client'
      requires_tools 'rsync', package: 'rsync', on: :host

      option :as
      # Extra rsync flags, an array of strings (each one is shell-escaped)
      option :options
      option :compress

      def remote_interactor
        @remote_interactor ||= Interactors::RsyncInteractor.new(
          input.local? ? host(option(:to)) : input.host,
          @job,
          option(:as),
          @logger,
          # Read through the metadata: Metadata::Agent#options is the
          # definition of the options, not the "options" option
          compress: @metadata.option(:compress),
          options: @metadata.option(:options)
        )
      end

      def remote_resource
        send("#{input.type}_resource", host(option(:to)))
      end
    end
  end
end
