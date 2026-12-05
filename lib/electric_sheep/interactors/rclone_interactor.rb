require 'json'

module ElectricSheep
  module Interactors
    # Drives the local rclone binary through a shell interactor. Resource
    # paths are rclone paths ("remote:path/to/object").
    class RcloneInteractor
      include Helpers::ShellSafe
      include Entries

      def initialize(shell, config: nil, flags: [])
        @shell = shell
        @config = config
        @flags = Array(flags)
      end

      def in_session(&_)
        # Stateless
        yield
      end

      def upload!(from, to, local)
        transfer(from.directory?, local.expand_path(from.path), remote(to))
      end

      def download!(from, to, local)
        transfer(from.directory?, remote(from), local.expand_path(to.path))
      end

      def delete!(resource)
        run(resource.directory? ? 'purge' : 'deletefile', remote(resource))
      end

      def stat(resource)
        JSON.parse(run('size', '--json', remote(resource))[:out]).fetch('bytes')
      end

      # Names of the entries directly inside "remote:path". Empty if the
      # directory does not exist.
      def list_files(directory)
        entries(directory).map { |entry| entry['Name'] }
      end

      # Deletes an entry, recursively if it is a directory.
      def delete_entry!(directory, name)
        check_entry_name!(name)
        entry = entries(directory).find { |e| e['Name'] == name }
        return unless entry

        path = join(directory, name)
        run(entry['IsDir'] ? 'purge' : 'deletefile', path)
      end

      private

      def remote(resource)
        "#{resource.remote}:#{resource.path}"
      end

      def transfer(directory, source, target)
        run(directory ? 'copy' : 'copyto', source, target)
      end

      def entries(directory)
        out = run('lsjson', '--no-modtime', '--no-mimetype', directory)[:out]
        JSON.parse(out.presence || '[]')
      rescue RuntimeError => e
        raise unless e.message =~ /not found/i

        []
      end

      def join(directory, name)
        directory.end_with?(':', '/') ? "#{directory}#{name}" : "#{directory}/#{name}"
      end

      def run(command, *args)
        @shell.exec(*cmd(command, args))
      end

      def cmd(command, args)
        ['rclone', command, *(@config ? ['--config', @config] : []), *@flags,
         *args].map { |arg| shell_safe(arg.to_s) }.join(' ')
      end
    end
  end
end
