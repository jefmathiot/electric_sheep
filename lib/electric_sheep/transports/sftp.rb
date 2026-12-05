require 'net/sftp'

module ElectricSheep
  module Transports
    class SFTP
      include Transport

      register as: 'sftp'

      option :as

      def remote_interactor
        @remote_interactor ||= Interactors::SftpInteractor.new(
          input.local? ? host(option(:to)) : input.host,
          @job,
          option(:as),
          @logger
        )
      end

      def remote_resource
        send("#{input.type}_resource", host(option(:to)))
      end
    end
  end
end
