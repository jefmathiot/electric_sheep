module ElectricSheep
  module Commands
    module Compression
      # Helpers shared by the tar based compression commands.
      module TarArchive
        private

        def input_path
          shell.safe(shell.expand_path(input.path))
        end

        def archive_path(archive)
          shell.safe(shell.expand_path(archive.path))
        end

        def exclude(cmd)
          return unless input.directory?

          paths = option(:exclude)
          (paths.is_a?(Enumerable) && paths || [paths]).compact.each do |path|
            cmd << " --exclude #{shell.safe(path)}"
          end
        end
      end
    end
  end
end
