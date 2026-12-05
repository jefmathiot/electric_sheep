module ElectricSheep
  module Interactors
    # Same SSH session, key selection and host key checking as the
    # SshInteractor, but transfers files with Net::SFTP.
    class SftpInteractor < SshInteractor
      include Entries

      NO_SUCH_FILE = 2

      # Opens a dedicated SFTP channel for the duration of the block. The
      # channel is closed afterwards: a lingering channel would block the
      # event loop of later exec calls on the same SSH session.
      def with_sftp
        sftp = Net::SFTP::Session.new(session).connect!
        begin
          yield sftp
        ensure
          sftp.close_channel
        end
      end

      def upload!(from, to, local)
        target = expand_path(to.path)
        exec "mkdir -p #{shell_safe(File.dirname(target))}" if from.directory?
        with_sftp do |sftp|
          sftp.upload!(local.expand_path(from.path), target, mkdir: true)
        end
      end

      def download!(from, to, local)
        with_sftp do |sftp|
          sftp.download!(expand_path(from.path), local.expand_path(to.path),
                         recursive: from.directory?)
        end
      end

      # Names of the entries directly inside the (expanded) remote directory.
      def list_files(directory)
        with_sftp { |sftp| entry_names(sftp, directory) }
      rescue Net::SFTP::StatusException => e
        raise unless e.code == NO_SUCH_FILE

        []
      end

      # Deletes an entry, recursively if it is a directory.
      def delete_entry!(directory, name)
        check_entry_name!(name)
        with_sftp { |sftp| remove_recursively(sftp, File.join(directory, name)) }
      end

      private

      def entry_names(sftp, directory)
        sftp.dir.entries(directory).map(&:name) - %w[. ..]
      end

      def remove_recursively(sftp, path)
        if sftp.lstat!(path).directory?
          entry_names(sftp, path).each do |child|
            remove_recursively(sftp, File.join(path, child))
          end
          sftp.rmdir!(path)
        else
          sftp.remove!(path)
        end
      end
    end
  end
end
