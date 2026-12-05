module ElectricSheep
  module Interactors
    class ShellInteractor < Base
      include ShellStat
      include Entries

      def exec(*cmd)
        _exec(*cmd) do |cmd_as_string|
          Spawn.exec(cmd_as_string, @logger)
        end
      end

      # Entry names directly inside a local directory. Uses Ruby's Dir and
      # FileUtils rather than the shell: names with spaces, quotes or
      # newlines need no escaping and no process is spawned.
      def list_files(directory)
        return [] unless File.directory?(directory)

        Dir.children(directory)
      end

      # Deletes an entry, recursively if it is a directory.
      def delete_entry!(directory, name)
        check_entry_name!(name)
        FileUtils.rm_rf(File.join(directory, name))
      end

      protected

      def build_session; end
    end
  end
end
