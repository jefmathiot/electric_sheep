require 'spec_helper'
describe ElectricSheep::Commands::Compression::TarGz do
  include Support::Command

  it { defines_options :delete_source }

  it 'should have registered as "tar_gz"' do
    ElectricSheep::Agents::Register.command('tar_gz').must_equal subject
  end

  def expects_log
    logger.expects(:info).in_sequence(seq).with(
      regexp_matches(%r{^Compressing /tmp/[\w.-]+ to [\w.-]+\.tar\.gz$})
    )
  end

  def self.describe_compression(input_type, delete_source, exclude = [])
    describe "with a #{input_type} as the input " \
      "(delete source: #{delete_source})" do
      executing do
        let(:output_name) { "some-#{input_type}-20140605-040302" }
        let(:output_ext) { '.tar.gz' }
        let(:output_type) { :file }
        let(:input) { send(input_type, "/tmp/some-#{input_type}") }

        it "compresses the provided #{input_type}" do
          escapes input.path, output_path
          agent_metadata.expects(:delete_source).returns(delete_source)
          if input_type == :directory
            agent_metadata.expects(:exclude).returns(exclude)
          end
          escaped = exclude.map do |path|
            "escaped_#{path}".tap do |escaped_path|
              shell.expects(:safe).with(path).returns(escaped_path)
            end
          end
          cmds = [
            "cd #{File.dirname(input.path)}; " \
            "tar #{escaped.map { |path| "--exclude #{path} " }.join}" \
            "-cvzf #{safe_output_path} " \
            "#{File.basename(input.path)} 1>&2"
          ]
          cmds << "rm -rf #{input.path}" if delete_source
          shell.expects(:expand_path).at_least(1).with(input.path)
               .returns(input.path)
          expects_stat(input_type, input, 4096)
          ensure_execution(*cmds)
          input.transient?.must_equal true if delete_source
        end
      end
    end
  end

  describe_compression :file, false
  describe_compression :directory, false
  describe_compression :file, true
  describe_compression :directory, true
  describe_compression :directory, true, %w(file1 file2)

  describe 'with a file having an extension' do
    executing do
      let(:output_name) { 'dump-20140605-040302' }
      let(:output_ext) { '.sql.tar.gz' }
      let(:output_type) { :file }
      let(:input) { file('/tmp/dump.sql') }

      it 'keeps the original extension' do
        escapes input.path, output_path
        agent_metadata.expects(:delete_source).returns(false)
        shell.expects(:expand_path).at_least(1).with(input.path)
             .returns(input.path)
        expects_stat(:file, input, 4096)
        ensure_execution(
          "cd /tmp; tar -cvzf #{safe_output_path} dump.sql 1>&2"
        )
      end
    end
  end
end
