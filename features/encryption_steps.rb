Given(/^a secret$/) do
  @secret = "password"
end

When(/^I tell the sheep to encrypt the secret$/) do
  options="-a -k #{acceptance_dir}/public_key.gpg #{@secret}"
  step "I successfully run `bundle exec #{electric_sheep} encrypt #{options}`"
end

Then(/^I should see the ASCII\-armored cipher text$/) do
  step "the output should match /^-----BEGIN PGP MESSAGE-----/"
end

When(/^I tell the sheep to encrypt a secret in compact format$/) do
  options="-k #{acceptance_dir}/public_key.gpg #{@secret}"
  step "I successfully run `bundle exec #{electric_sheep} encrypt #{options}`"
end

Then(/^I should only see the data part of the cipher text$/) do
  step "the output should match /^hQEMA5/"
end

Given(/^Electric Sheep has access to a valid private key$/) do
  # Do nothing, the project will fail unless the encrypted secrets are correct
end

Then(/^everything goes well$/) do
  step "the exit status should be 0"
end

Then(/^the file should have been encrypted$/) do
  filename = File.basename(Dir.glob("tmp/#{@job}/dummy-*.gpg").first)
  @encrypted_file = "#{@job}/#{filename}"
  expect(@encrypted_file).not_to have_file_content(/SECRET/)
end

Then(/^I should be able to decrypt it back$/) do
  args = "-k #{acceptance_dir}/private_key.gpg"
  args << " #{@encrypted_file}"
  args << " clear-text"
  step "I successfully run `bundle exec #{electric_sheep} decrypt #{args}`"
  expect('clear-text').to have_file_content(/SECRET/)
end

Given(/^a local file containing private data$/) do
  @resource_name = "dummy.file"
  write_file(@resource_name, "SECRET\n")
end

Given(/^a remote file containing private data in the job "(.*?)"$/) do |job|
  step "a remote file containing \"SECRET\" in the job \"#{job}\""
end

Then(/^the file should have been encrypted with age$/) do
  encrypted = Dir.glob("tmp/#{@job}/dummy-*.age").first
  expect(encrypted).not_to be_nil, 'encrypted file not found'
  @age_file = File.expand_path(encrypted)
  expect(File.binread(@age_file)).not_to include('SECRET')
  expect(File.binread(@age_file)).to start_with('age-encryption.org/v1')
end

Then(/^I should be able to decrypt it with the age private key$/) do
  identity = File.join(acceptance_dir, 'age', 'key.txt')
  clear = `age -d -i #{Shellwords.escape(identity)} #{Shellwords.escape(@age_file)}`
  expect($?.success?).to be(true), 'age failed to decrypt the file'
  expect(clear).to match(/SECRET/)
end
