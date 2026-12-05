module ElectricSheep
  module Commands
    module Compression
      class TarGz
        include ElectricSheep::Command
        include DeleteSource
        include TarArchive

        register as: 'tar_gz'
        requires_tools 'tar', package: 'tar'
        option :exclude

        def perform!
          extension = appended_extension('.tar.gz')
          logger.info "Compressing #{input.path} to #{input.basename}#{extension}"
          file_resource(host, extension: extension).tap do |archive|
            compress!(input_path, archive)
          end
        end

        private

        def compress!(input_path, archive)
          shell.exec cmd(input_path, archive)
          delete_source! input_path
        end

        def cmd(input_path, archive)
          cmd = "cd #{File.dirname(input_path)};"
          cmd << ' tar'
          exclude(cmd)
          cmd << " -cvzf #{archive_path(archive)} "
          cmd << "#{File.basename(input_path)} 1>&2"
        end
      end
    end
  end
end
