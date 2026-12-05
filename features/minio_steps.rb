require 'fog/aws'

module MinioHelpers
  BUCKET = 'acceptance'.freeze

  def minio_files
    @minio_files ||= Fog::Storage.new(
      provider: 'AWS', aws_access_key_id: 'sheep-access',
      aws_secret_access_key: 'sheep-secret-key', region: 'us-east-1',
      endpoint: ENV.fetch('MINIO_ENDPOINT'), path_style: true
    ).directories.get(BUCKET).files
  end

  def minio_keys(prefix)
    minio_files.all(prefix: prefix).map(&:key)
  end

  def minio_purge
    minio_files.all.each(&:destroy)
  end
end
World(MinioHelpers)

Before do
  minio_purge
end

Given(/^a local file named "(.*?)" of (\d+) bytes$/) do |file, size|
  @resource_name = file
  step "a #{size} byte file named \"#{file}\""
end

Given(/^the MinIO bucket contains the object "(.*?)"$/) do |key|
  minio_files.create(key: key, body: 'minio object content')
end

Given(/^the MinIO bucket contains old backups of the file under "(.*?)"$/) do |prefix|
  %w[20240101-000000 20240101-120000 20240102-000000 20240103-000000].each do |ts|
    minio_files.create(key: "#{prefix}/dummy-#{ts}.file", body: 'old')
  end
  %w[dummy-20240101-000000.file.bak other-20240101-000000.file].each do |decoy|
    minio_files.create(key: "#{prefix}/#{decoy}", body: 'decoy')
  end
end

Then(/^the MinIO bucket should contain "(.*?)" of (\d+) bytes$/) do |pattern, size|
  prefix = pattern[%r{\A[^\\]*/}]
  key = minio_keys(prefix).find { |k| k.match?(/\A#{pattern}\z/) }
  expect(key).not_to be_nil, "no key matching #{pattern} in #{minio_keys(prefix)}"
  expect(minio_files.head(key).content_length).to eq(size.to_i)
end

Then(/^the local file should have been removed$/) do
  refute_local_file_exists? @resource_name
end

Then(/^the local file should still exist$/) do
  assert_local_file_exists? @resource_name
end

Then(/^the MinIO object should have been downloaded to the localhost$/) do
  downloads = Dir[File.join(expand_path('.'), '**', 'dummy-*.file')]
  expect(downloads).not_to be_empty
  expect(File.read(downloads.first)).to eq('minio object content')
end

Then(/^the MinIO object "(.*?)" should still exist$/) do |key|
  expect(minio_keys(key)).to include(key)
end

Then(/^the MinIO "(.*?)" listing should only contain the 2 newest backups and the unrelated keys$/) do |prefix|
  keys = minio_keys("#{prefix}/").map { |k| k.delete_prefix("#{prefix}/") }
  backups = keys.grep(/\Adummy-\d{8}-\d{6}\.file\z/)
  expect(backups.size).to eq(2)
  expect(backups).to include('dummy-20240103-000000.file')
  expect(keys).to include('dummy-20240101-000000.file.bak', 'other-20240101-000000.file')
  expect(keys.size).to eq(4)
end
