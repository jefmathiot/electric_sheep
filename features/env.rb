require 'aruba/cucumber'
require 'pathname'
require 'shellwords'
require 'colorize'

ENV['ELECTRIC_SHEEP_ENV'] = 'test'.freeze

# Endpoint of the MinIO container (S3-compatible service). MINIO_PORT= (empty)
# means a random published port, which docker compose can tell.
unless ENV['MINIO_ENDPOINT']
  port = ENV.fetch('MINIO_PORT', '9000')
  if port.empty?
    published = `docker compose -f acceptance/docker-compose.yml -p electric-sheep-acceptance port minio 9000 2>/dev/null`.strip
    port = published.split(':').last.to_s
  end
  ENV['MINIO_ENDPOINT'] = "http://127.0.0.1:#{port}"
end

module ElectricSheep
  module Acceptance
    attr_accessor :electric_dir

    def electric_sheep
      File.join(electric_dir, 'bin/electric_sheep')
    end

    def sheepfile
      @sheepfile || File.join(acceptance_dir, 'Sheepfile')
    end

    def acceptance_dir
      File.join(electric_dir, 'acceptance')
    end

    def timestamped_resource(resource)
      extension = File.extname(resource)
      path_items = [File.basename(resource, extension)]
      if Pathname.new(resource).absolute?
        path_items.unshift File.dirname(resource)
      end
      "#{File.join(path_items.compact)}-*-*#{extension}"
    end

    SSH_OPTIONS = [
      '-o', 'StrictHostKeyChecking=no',
      '-o', 'UserKnownHostsFile=/dev/null',
      '-o', 'PasswordAuthentication=no',
      '-o', 'LogLevel=ERROR',
      '-p', '2222'
    ].freeze

    def assert_remote_file_exists?(path)
      ssh_run_simple("ls #{path}", 10)
    end

    def refute_remote_file_exists?(path)
      ssh_run_simple("ls #{path}", 10, fail_on_error: false)
      expect(last_command_started).not_to have_exit_status(0),
                                          "expected #{path} to be absent"
    end

    def refute_local_file_exists?(path)
      expect(File.exist?(expand_path(path)))
        .to be(false), "expected #{expand_path(path)} to be absent"
    end

    def assert_local_file_exists?(path)
      expect(File.exist?(expand_path(path)))
        .to be(true), "expected #{expand_path(path)} to be present"
    end

    def ssh_run_simple(cmd, timeout = nil, key: 'id_ed25519',
                       fail_on_error: true)
      options = SSH_OPTIONS + ['-i', File.join(acceptance_dir, 'ssh', key)]
      command = "ssh #{options.join(' ')} sheep@127.0.0.1 " \
                "#{Shellwords.escape(cmd)}"
      opts = { fail_on_error: fail_on_error }
      opts[:exit_timeout] = timeout if timeout
      run_command_and_stop(command, opts)
    end

    def with_multiple_files(directory, &_block)
      @files = [1, 2, 3].map do |index|
        "dummy.file.#{index}".tap do |file|
          yield directory, file
        end
      end
    end
  end
end

World(ElectricSheep::Acceptance)

# Aruba mocks HOME as <working_directory>/..; keep the real one so gpg and the
# default working directories (~/.electric_sheep) behave as in production.
REAL_HOME = Dir.home

Aruba.configure do |config|
  config.home_directory = REAL_HOME
  config.exit_timeout = 15
  # Kept as 'tmp' (instead of Aruba's default 'tmp/aruba'): the Sheepfiles and
  # the S3 test provider rely on this directory name.
  config.working_directory = 'tmp'
end

Before do
  FileUtils.rm_f '/tmp/electric_sheep_acceptance_known_hosts'
  self.electric_dir = File.expand_path('.')
  ssh_run_simple 'rm -rf /tmp/acceptance /tmp/acceptance_backup'
  ssh_run_simple 'rm -rf /home/sheep/.electric_sheep'
  FileUtils.rm_rf "#{`echo $HOME`.strip}/.electric_sheep/working-directories"
end
