require 'spec_helper'
describe ElectricSheep::Commands::Compression::TarZstd do
  include Support::Command

  it { defines_options :delete_source, :exclude, :level }

  ensure_registration 'tar_zstd'

  def expects_log
    logger.expects(:info).in_sequence(seq).with(
      regexp_matches(%r{^Compressing /tmp/[\w.-]+ to [\w.-]+\.tar\.zst$})
    )
  end

  def zstd_cmds(dir, base, exclude, level)
    tmp = "#{safe_output_path}.tmp"
    "cd #{dir}; tar#{exclude.map { |e| " --exclude escaped_#{e}" }.join}" \
    " -cf #{tmp} #{base} 1>&2" \
    " && zstd -q -T0 -#{level} --rm -f #{tmp} -o #{safe_output_path}" \
    " || { rm -f #{tmp} #{safe_output_path}; false; }"
  end

  def self.describe_compression(input_type, delete_source, exclude = [])
    describe "with a #{input_type} as the input " \
      "(delete source: #{delete_source})" do
      executing do
        let(:output_name) { "some-#{input_type}-20140605-040302" }
        let(:output_ext) { '.tar.zst' }
        let(:output_type) { :file }
        let(:input) { send(input_type, "/tmp/some-#{input_type}") }

        it "compresses the provided #{input_type}" do
          escapes input.path, output_path, "#{output_path}.tmp"
          agent_metadata.stubs(:level).returns(nil)
          agent_metadata.expects(:delete_source).returns(delete_source)
          agent_metadata.stubs(:level).returns(3)
          agent_metadata.expects(:exclude).returns(exclude) if input_type == :directory
          exclude.each do |path|
            shell.expects(:safe).with(path).returns("escaped_#{path}")
          end
          cmds = [zstd_cmds('/tmp', "some-#{input_type}", exclude, 3)]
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
  describe_compression :directory, true, %w[file1 file2]

  describe 'with a custom level and an extension' do
    executing do
      let(:output_name) { 'dump-20140605-040302' }
      let(:output_ext) { '.sql.tar.zst' }
      let(:output_type) { :file }
      let(:input) { file('/tmp/dump.sql') }

      it 'keeps the original extension and uses the level' do
        escapes input.path, output_path, "#{output_path}.tmp"
        agent_metadata.stubs(:delete_source).returns(false)
        agent_metadata.stubs(:level).returns(19)
        shell.expects(:expand_path).at_least(1).with(input.path)
             .returns(input.path)
        expects_stat(:file, input, 4096)
        ensure_execution(zstd_cmds('/tmp', 'dump.sql', [], 19))
      end
    end
  end

  describe 'validating the level' do
    [0, 20, 'fast', -1, nil].each do |level|
      it "rejects #{level.inspect}" do
        metadata = mock
        metadata.stubs(:level).returns(level)
        command = subject.new(mock, mock, mock, file('/tmp/f'), metadata)
        error = proc { command.perform! }.must_raise ElectricSheep::SheepException
        error.message.must_match(/Invalid zstd level/)
      end
    end
  end
end
