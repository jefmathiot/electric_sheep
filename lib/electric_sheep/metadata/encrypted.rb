module ElectricSheep
  module Metadata
    class Encrypted
      def initialize(options, cipher_text)
        @options = options
        @cipher_text = cipher_text
      end

      def decrypt
        RequiredTools.ensure_on_master!('gpg', package: 'gnupg')
        Crypto.gpg.string(Spawn).decrypt(@options.with, @cipher_text)
      end
    end
  end
end
