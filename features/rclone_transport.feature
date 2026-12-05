Feature: rclone transport
  In order to put my backup files in safe locations
  As a backup operator
  I want to move and copy files and directories using rclone

  Background:
    Given an rclone remote pointing at the target host

  Scenario: Copy a file using rclone from the localhost to a remote
    Given a local file
    When I tell the sheep to work on job "rclone-copy-local-to-remote"
    Then the file should have been copied to the remote host

  Scenario: Move a file using rclone from the localhost to a remote
    Given a local file
    When I tell the sheep to work on job "rclone-move-local-to-remote"
    Then the file should have been moved to the remote host

  Scenario: Copy a directory using rclone from the localhost to a remote
    Given a local directory containing multiple files
    When I tell the sheep to work on job "rclone-copy-directory-local-to-remote"
    Then the directory should have been copied to the remote host

  Scenario: Copy a file using rclone from a remote to the localhost
    Given a remote file in the job "rclone-copy-remote-to-local"
    When I tell the sheep to work on job "rclone-copy-remote-to-local"
    Then the file should have been copied to the localhost

  Scenario: Move a file using rclone from a remote to the localhost
    Given a remote file in the job "rclone-move-remote-to-local"
    When I tell the sheep to work on job "rclone-move-remote-to-local"
    Then the file should have been moved to the localhost

  Scenario: Copy a directory using rclone from a remote to the localhost
    Given a remote directory containing multiple files in the job "rclone-copy-directory-remote-to-local"
    When I tell the sheep to work on job "rclone-copy-directory-remote-to-local"
    Then the directory should have been copied to the localhost

  Scenario: Move a file named with special characters
    Given a local file named with special characters
    Then I should be able to tell the sheep to work on job "rclone-special-chars-file"

  Scenario: Notify on failed rclone transfer
    Given I tell the sheep to work on failing job "rclone-failure"
    Then I am notified the rclone transfer failed
