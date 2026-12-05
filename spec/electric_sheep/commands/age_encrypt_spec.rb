require 'spec_helper'

describe ElectricSheep::Commands::AgeEncrypt do
  include Support::Command

  it { defines_options :recipients, :recipients_file, :armor, :delete_source }

  ensure_registration 'age_encrypt'

  def expects_log
    logger.expects(:info).in_sequence(seq).with(
      regexp_matches(/^Encrypting "[\w.-]+" with age$/)
    )
  end

  def stub_metadata(options = {})
    [:recipients, :recipients_file, :armor, :delete_source].each do |attr|
      agent_metadata.stubs(attr).returns(options[attr])
    end
  end

  def run_encryption(cmd, delete_source: false)
    shell.expects(:expand_path).at_least(1).with(input.path)
         .returns(input.path)
    expects_stat(:file, input, 4096)
    cmds = [cmd]
    cmds << "rm -rf #{input.path}" if delete_source
    ensure_execution(*cmds)
  end

  executing do
    let(:output_name) { 'file-20140605-040302' }
    let(:output_ext) { '.age' }
    let(:output_type) { :file }
    let(:input) { file('/tmp/file') }

    it 'encrypts for a single recipient' do
      stub_metadata recipients: 'age1$abc'
      escapes input.path, output_path, 'age1$abc'
      run_encryption "age -e -r age1\\$abc -o #{safe_output_path} /tmp/file"
    end

    it 'encrypts for multiple recipients and a recipients file' do
      stub_metadata recipients: ['age1abc', 'ssh-ed25519 AAA'],
                    recipients_file: '/etc/age recipients'
      escapes input.path, output_path, 'age1abc', 'ssh-ed25519 AAA',
              '/etc/age recipients'
      run_encryption 'age -e -r age1abc -r ssh-ed25519\ AAA ' \
                     '-R /etc/age\ recipients ' \
                     "-o #{safe_output_path} /tmp/file"
    end

    it 'supports a recipients file only' do
      stub_metadata recipients_file: '/etc/recipients'
      escapes input.path, output_path, '/etc/recipients'
      run_encryption "age -e -R /etc/recipients -o #{safe_output_path} " \
                     '/tmp/file'
    end

    it 'armors the output' do
      stub_metadata recipients: 'age1abc', armor: true
      escapes input.path, output_path, 'age1abc'
      run_encryption "age -e -a -r age1abc -o #{safe_output_path} /tmp/file"
    end

    it 'removes the input' do
      stub_metadata recipients: 'age1abc', delete_source: true
      escapes input.path, output_path, 'age1abc'
      run_encryption "age -e -r age1abc -o #{safe_output_path} /tmp/file",
                     delete_source: true
      input.transient?.must_equal true
    end
  end

  executing do
    let(:output_name) { 'dump-20140605-040302' }
    let(:output_ext) { '.tar.gz.age' }
    let(:output_type) { :file }
    let(:input) { file('/tmp/dump.tar.gz') }

    it 'keeps the original extension' do
      stub_metadata recipients: 'age1abc'
      escapes input.path, output_path, 'age1abc'
      run_encryption "age -e -r age1abc -o #{safe_output_path} " \
                     '/tmp/dump.tar.gz'
    end
  end

  describe 'without any recipient' do
    [nil, [], ''].each do |value|
      it "fails with recipients #{value.inspect}" do
        metadata = mock
        metadata.stubs(:recipients).returns(value)
        metadata.stubs(:recipients_file).returns(nil)
        command = subject.new(mock, mock, mock, file('/tmp/f'), metadata)
        error = proc { command.perform! }.must_raise ElectricSheep::SheepException
        error.message.must_match(/at least one/)
      end
    end
  end
end
