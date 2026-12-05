module ElectricSheep
  module Interactors
    # Shared helpers for the retention contract (list_files / delete_entry!).
    module Entries
      protected

      def check_entry_name!(name)
        return if name.present? && !name.include?('/') &&
                  !%w[. ..].include?(name)

        raise SheepException, "Invalid entry name \"#{name}\""
      end
    end

    # list_files / delete_entry! for any interactor able to exec a shell
    # command on the side where the entries live.
    module RemoteEntries
      include Entries
      include Helpers::ShellSafe

      # Names of the entries directly inside the (expanded) remote directory,
      # [] if it does not exist. Relies on `ls -A1`: names containing a
      # newline are split and therefore never match a backup name, so they
      # are never deleted.
      def list_files(directory)
        safe = shell_safe(directory)
        out = exec("if [ -d #{safe} ]; then ls -A1 #{safe}; fi")[:out]
        out.split("\n").reject(&:empty?)
      end

      # Deletes an entry, recursively if it is a directory.
      def delete_entry!(directory, name)
        check_entry_name!(name)
        exec "rm -rf #{shell_safe(File.join(directory, name))}"
      end
    end
  end
end
