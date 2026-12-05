require 'spec_helper'

describe ElectricSheep::Metadata::Encrypted do
  it 'requires gpg on the master' do
    ElectricSheep::RequiredTools::Checker.expects(:ensure!).with(
      [ElectricSheep::RequiredTools::Tool.new('gpg', 'gnupg', :master, nil)],
      ElectricSheep::Spawn, 'localhost'
    )
    ElectricSheep::Crypto.gpg.stubs(:string).returns(mock(decrypt: 'PLAIN'))
    subject.new(mock(with: 'key'), 'CIPHER').decrypt
  end

  it 'decrypts cipher text' do
    stub_tool_checks
    ElectricSheep::Crypto.gpg.expects(:string).returns(encryptor = mock)
    '/path/to/private/key'.tap do |key|
      encryptor.expects(:decrypt).with(key, 'CIPHER').returns('PLAIN')
      decrypt_options = mock(with: key)
      subject.new(decrypt_options, 'CIPHER').decrypt.must_equal 'PLAIN'
    end
  end
end
