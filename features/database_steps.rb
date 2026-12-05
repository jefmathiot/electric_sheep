Then(/^a MongoDB dump of the database should have been created$/) do
  files=Dir.glob(File.join('tmp', @job, 'control\*db*', 'control\*db', '*.bson')).first
  raise "Dump not found" unless files
end

Then(/^a dump should exist with "(.*?)" and without "(.*?)"$/) do |contents, excluded|
  file = Dir.glob(File.join('tmp', @job, "control\*db*")).first
  raise 'Dump not found' unless file
  raise 'Not a dump' unless File.read(file) =~ /#{contents}/
  raise 'Should have excluded table2' if File.read(file) =~ /#{excluded}/
end

Then(/^a dump of the MySQL database should have been created$/) do
  step 'a dump should exist with "CREATE TABLE `table1`" ' \
    'and without "CREATE TABLE `table2`"'
end

Then(/^a dump of the PostgreSQL database should have been created$/) do
  # Recent pg_dump versions schema-qualify table names
  step 'a dump should exist with "CREATE TABLE (public\\.)?table1" ' \
    'and without "CREATE TABLE (public\\.)?table2"'
end

Then(/^I am notified the mysqldump failed due to an authentication failure$/) do
  # MariaDB reports 1698 (instead of MySQL's 1045) for some unknown users
  step 'the output should match /mysqldump: Got error: (1045|1698)/'
end

Then(/^I am notified the mysqldump failed due to an unknown database$/) do
  step 'the output should contain "mysqldump: Got error: 1044"'
end

Then(/^I am notified the mongodump command failed$/) do
  step 'the output should match /Command terminated with exit status: [1-9]/'
end

Then(/^I am notified the pg_dump failed due to an authentication failure$/) do
  step 'the output should contain "password authentication failed for user"'
end

Then(/^I am notified the pg_dump failed due to an unknown database$/) do
  step 'the output should match /database "unknown" does not exist/'
end

Then(/^a custom format dump of the PostgreSQL database should have been created on the remote host$/) do
  dump = "/tmp/acceptance/#{@job}/control*db-*-*.dump"
  assert_remote_file_exists?(dump)
  ssh_run_simple("pg_restore -l #{dump} | grep -E 'TABLE .* table1'", 10)
end

Then(/^the dump of the MySQL database should contain the stored procedure and the trigger$/) do
  file = Dir.glob(File.join('tmp', @job, 'control *db*')).first
  raise 'Dump not found' unless file
  content = File.read(file)
  expect(content).to match(/PROCEDURE [`"]?count_table1/)
  expect(content).to match(/TRIGGER .*table1_before_insert/)
end

Then(/^a Redis dump should have been created on the remote host$/) do
  dump = "/tmp/acceptance/#{@job}/redis-*-*.rdb"
  assert_remote_file_exists?(dump)
  ssh_run_simple("test -s #{dump}", 10)
  ssh_run_simple("head -c 5 #{dump} | grep -q REDIS", 10)
  ssh_run_simple("grep -aq 'value 7' #{dump}", 10)
end

Then(/^I am notified the Redis dump failed$/) do
  step 'the output should match /Command terminated with exit status: [1-9]|Could not connect/'
end
