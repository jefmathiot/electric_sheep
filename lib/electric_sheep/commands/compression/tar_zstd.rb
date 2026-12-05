module ElectricSheep
  module Commands
    module Compression
      class TarZstd
        include ElectricSheep::Command
        include DeleteSource
        include TarArchive

        register as: 'tar_zstd'
        requires_tools 'tar', package: 'tar'
        requires_tools 'zstd', package: 'zstd'
        option :exclude
        option :level, default: 3

        def perform!
          level = compression_level
          extension = appended_extension('.tar.zst')
          logger.info "Compressing #{input.path} to #{input.basename}#{extension}"
          file_resource(host, extension: extension).tap do |archive|
            compress!(input_path, archive, level)
          end
        end

        private

        def compress!(input_path, archive, level)
          shell.exec cmd(input_path, archive, level)
          delete_source! input_path
        end

        # A plain "tar -cf - | zstd" pipeline would hide a tar failure, as
        # POSIX sh has no pipefail (the exit status is the one of zstd). The
        # tarball is therefore written to a temporary file first, and zstd
        # only runs (and removes the tarball, --rm) if tar succeeded. The
        # temporary file is cleaned up and the command fails otherwise. This
        # costs temporary disk space equal to the uncompressed archive.
        def cmd(input_path, archive, level)
          tmp = shell.safe("#{shell.expand_path(archive.path)}.tmp")
          out = archive_path(archive)
          cmd = "cd #{File.dirname(input_path)};"
          cmd << ' tar'
          exclude(cmd)
          cmd << " -cf #{tmp} #{File.basename(input_path)} 1>&2"
          cmd << " && zstd -q -T0 -#{level} --rm -f #{tmp} -o #{out}"
          cmd << " || { rm -f #{tmp} #{out}; false; }"
        end

        def compression_level
          level = Integer(option(:level), exception: false)
          return level if level && (1..19).cover?(level)

          raise SheepException,
                "Invalid zstd level \"#{option(:level)}\", expected 1 to 19"
        end
      end
    end
  end
end
