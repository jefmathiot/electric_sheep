module ElectricSheep
  module Interactors
    class SshInteractor < Base
      include ShellStat
      include Helpers::ShellSafe

      # standard: accept unknown hosts and remember them, reject changed keys
      # strict: only accept hosts already present in the known_hosts file
      HOST_KEY_VERIFIERS = { standard: :accept_new, strict: :always }.freeze
      DEFAULT_KEYS = %w(~/.ssh/id_ed25519 ~/.ssh/id_ecdsa ~/.ssh/id_rsa).freeze

      def initialize(host, job, user, logger = nil)
        super(host, job, logger)
        @user = user
      end

      def exec(*cmd)
        _exec(*cmd) do |cmd_as_string|
          result = session_exec(cmd_as_string)
          session.loop
          [:out, :err].each do |key|
            result[key] = result[key].chomp
          end
          result
        end
      end

      def close
        session.close
      end

      def scp
        session.scp
      end

      def upload!(from, to, local)
        source = local.expand_path(from.path)
        target = expand_path(to.path)
        copy_paths(source, target, self, from.directory?) do |src, dest|
          scp.upload! src, dest, recursive: from.directory?
        end
      end

      def download!(from, to, local)
        source = expand_path(from.path)
        target = local.expand_path(to.path)
        copy_paths(source, target, local, from.directory?) do |src, dest|
          scp.download! src, dest, recursive: from.directory?
        end
      end

      protected

      def build_session
        Net::SSH.start(@host.hostname, @user, ssh_options)
      end

      def ssh_options
        key_data = PrivateKey.validate!(private_key)
        { port: @host.ssh_port, keys_only: true, auth_methods: %w(publickey),
          keys: [], key_data: [key_data], non_interactive: true }.tap do |opts|
          if options.known_hosts
            opts[:user_known_hosts_file] = File.expand_path(options.known_hosts)
          end
          opts[:verify_host_key] = host_key_checking
        end
      end

      def options
        @job.config.ssh_options
      end

      def host_key_checking
        mode = (options.host_key_checking || :standard).to_sym
        HOST_KEY_VERIFIERS.fetch(mode) do
          raise SheepException, "Unknown host key checking mode \"#{mode}\""
        end
      end

      def private_key
        @host.private_key_data || PrivateKey.from_file(@host.private_key) ||
          @job.private_key_data || PrivateKey.from_file(@job.private_key) ||
          PrivateKey.default_key
      end

      def copy_paths(source, target, context, directory, &_)
        if directory
          to_tmpdir(source, target, context) { |path| yield source, path }
        else
          yield source, target
        end
      end

      def to_tmpdir(source, target, context, &_)
        path = tmpdir(source, target)
        File.expand_path(File.join(path, '..')).tap do |parent|
          safe_parent = shell_safe(parent)
          context.exec "mkdir #{safe_parent}"
          yield parent
          context.exec "mv #{shell_safe(path)} #{shell_safe(target)}"
          context.exec "rm -rf #{safe_parent}"
        end
      end

      def tmpdir(source, target)
        File.join(File.dirname(target), Helpers::FSUtil.tempname,
                  File.basename(source))
      end

      def handle_errors(cmd, success, result)
        return if success
        result[:exit_status] = 1
        result[:err] << "Could not execute command #{cmd}"
      end

      def session_exec(cmd)
        result = { out: '', err: '', exit_status: 0 }
        session.open_channel do |channel|
          channel.exec(cmd) do |_, success|
            handle_errors(cmd, success, result)
            Callbacks.attach(channel, result, @logger)
          end
        end
        result
      end

      class Callbacks
        class << self
          def attach(channel, result, logger)
            [:on_data, :on_extended_data, :on_request].each do |method|
              send(method, channel, result, logger)
            end
          end

          def on_data(channel, result, logger)
            channel.on_data do |_, data|
              result[:out] << data
              logger&.debug result[:out]
            end
          end

          def on_extended_data(channel, result, _)
            channel.on_extended_data do |_, _, data|
              result[:err] << data
            end
          end

          def on_request(channel, result, _)
            channel.on_request('exit-status') do |_, data|
              result[:exit_status] = data.read_long
            end
          end
        end
      end

      class PrivateKey
        class << self
          # Ensure the key can be parsed (RSA, ECDSA or Ed25519, using either
          # the PEM or the OpenSSH format) and is not protected by a
          # passphrase, as we never prompt for one.
          def validate!(key_data)
            raise SheepException, 'No SSH private key found' if key_data.blank?
            Net::SSH::KeyFactory.load_data_private_key(key_data, nil, false)
            key_data
          rescue OpenSSL::PKey::PKeyError, ArgumentError,
                 Net::SSH::Exception, NotImplementedError => e
            raise SheepException, "Unable to load the SSH private key: #{e}"
          end

          def from_file(keyfile)
            return unless keyfile.present?
            keyfile = File.expand_path(keyfile)
            raise "Key file not found #{keyfile}" unless File.exist?(keyfile)
            File.read(keyfile)
          end

          def default_key
            DEFAULT_KEYS.each do |keyfile|
              return from_file(keyfile) if File.exist?(File.expand_path(keyfile))
            end
            nil
          end
        end
      end
    end
  end
end
