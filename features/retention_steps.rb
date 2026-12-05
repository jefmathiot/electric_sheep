Given(/^the remote job directory "(.*?)" contains old backups of the file$/) do |job|
  @job = job
  @dir = "/tmp/acceptance/#{job}"
  ssh_run_simple("mkdir -p #{@dir}")
  %w[20240101-000000 20240101-120000 20240102-000000 20240103-000000].each do |ts|
    ssh_run_simple("touch #{@dir}/dummy-#{ts}.file")
  end
  %w[dummy-20240101-000000.file.bak other-20240101-000000.file].each do |decoy|
    ssh_run_simple("touch #{@dir}/#{decoy}")
  end
end

def remote_listing
  ssh_run_simple("ls -1 #{@dir}")
  last_command_started.stdout.split("\n")
end

Then(/^the new backup and the newest old backup should remain on the remote host$/) do
  siblings = remote_listing.grep(/\Adummy-\d{8}-\d{6}\.file\z/)
  expect(siblings.size).to eq(2)
  expect(siblings).to include('dummy-20240103-000000.file')
end

Then(/^the older backups should have been pruned$/) do
  listing = remote_listing
  %w[20240101-000000 20240101-120000 20240102-000000].each do |ts|
    expect(listing).not_to include("dummy-#{ts}.file")
  end
end

Then(/^the latest backup of each of the last days should remain on the remote host$/) do
  listing = remote_listing
  expect(listing).to include('dummy-20240103-000000.file',
                             'dummy-20240102-000000.file')
  expect(listing.grep(/\Adummy-\d{8}-\d{6}\.file\z/).size).to eq(3)
  expect(listing).not_to include('dummy-20240101-000000.file')
end

Then(/^the unrelated files should remain on the remote host$/) do
  expect(remote_listing).to include('dummy-20240101-000000.file.bak',
                                    'other-20240101-000000.file')
end
