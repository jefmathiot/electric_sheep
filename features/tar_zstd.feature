Feature: Zstandard Tarball Compression
  In order to reduce usage of storage and bandwidth
  As a backup operator
  I want to compress files with tar and zstd on the remote host

  Scenario: Compress a file
    Given a remote file in the job "tar-zstd-file"
    When I tell the sheep to work on the job
    Then a zstd archive containing the file should have been created on the remote host

  Scenario: Compress a directory specifying files to exclude
    Given a remote directory containing multiple files in the job "tar-zstd-directory"
    When I tell the sheep to work on the job
    Then a zstd archive containing all but the excluded file should have been created on the remote host

  Scenario: Compress an unknown file
    Given I tell the sheep to work on failing job "tar-zstd-unknown-file"
    Then I am notified the compression command failed
