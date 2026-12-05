require 'tempfile'

module ElectricSheep
  module Interactors
    # Uses the SSH session (key selection, host key checking) for everything
    # but the transfers, which are performed by the local rsync binary.
    class RsyncInteractor < SshInteractor
      HOST_KEY_CHECKING = { accept_new: 'accept-new', always: 'yes' }.freeze

      def initialize(host, job, user, logger = nil, opts = {})
        super(host, job, user, logger)
        @compress = opts[:compress]
        @extra_options = Array(opts[:options])
      end

      def upload!(from, to, local)
        source = local.expand_path(from.path)
        target = expand_path(to.path)
        rsync(local, from.directory?, source, "#{remote_prefix}#{target}")
      end

      def download!(from, to, local)
        source = expand_path(from.path)
        target = local.expand_path(to.path)
        rsync(local, from.directory?, "#{remote_prefix}#{source}", target)
      end

      private

      def remote_prefix
        "#{@user}@#{@host.hostname}:"
      end

      def rsync(local, directory, source, target)
        with_keyfile do |keyfile|
          source, target = [source, target].map { |p| directory ? slash(p) : p }
          local.exec(command(keyfile, source, target))
        end
      end

      def slash(path)
        path.end_with?('/') ? path : "#{path}/"
      end

      def command(keyfile, source, target)
        ['rsync', '-a', '--partial', *(@compress ? ['-z'] : []),
         *@extra_options.map { |o| shell_safe(o) },
         '-e', shell_safe(ssh_command(keyfile)),
         shell_safe(source), shell_safe(target)].join(' ')
      end

      def ssh_command(keyfile)
        ['ssh', '-p', @host.ssh_port, '-i', shell_safe(keyfile),
         '-o', 'IdentitiesOnly=yes', '-o', 'BatchMode=yes',
         '-o', "StrictHostKeyChecking=#{strict_host_key_checking}",
         '-o', "UserKnownHostsFile=#{shell_safe(known_hosts)}"].join(' ')
      end

      def strict_host_key_checking
        HOST_KEY_CHECKING.fetch(host_key_checking)
      end

      def known_hosts
        File.expand_path(options.known_hosts || '~/.ssh/known_hosts')
      end

      def with_keyfile(&_)
        key = PrivateKey.validate!(private_key)
        file = Tempfile.new('electric_sheep_key')
        begin
          file.chmod(0o600)
          file.write(key.end_with?("\n") ? key : "#{key}\n")
          file.close
          yield file.path
        ensure
          file.close!
        end
      end
    end
  end
end
