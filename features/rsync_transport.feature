Feature: Rsync transport
  In order to put my backup files in safe locations
  As a backup operator
  I want to move and copy files and directories using rsync over SSH

  Scenario: Move a file using RSYNC from the localhost to a remote host
    Given a local file
    When I tell the sheep to work on job "rsync-move-local-to-remote"
    Then the file should have been moved to the remote host

  Scenario: Copy a file using RSYNC from the localhost to a remote host
    Given a local file
    When I tell the sheep to work on job "rsync-copy-local-to-remote"
    Then the file should have been copied to the remote host

  Scenario: Move a file using RSYNC from remote to local host
    Given a remote file in the job "rsync-move-remote-to-local"
    When I tell the sheep to work on job "rsync-move-remote-to-local"
    Then the file should have been moved to the localhost

  Scenario: Copy a file using RSYNC from remote to local host
    Given a remote file in the job "rsync-copy-remote-to-local"
    When I tell the sheep to work on job "rsync-copy-remote-to-local"
    Then the file should have been copied to the localhost

  Scenario: Copy and move a file using RSYNC
    Given a local file
    When I tell the sheep to work on job "rsync-copy-and-move"
    Then the file should have been copied and moved to the two remote hosts

  Scenario: Recursively move a directory contents using RSYNC from the localhost to a remote host
    Given a local directory containing multiple files
    When I tell the sheep to work on job "rsync-move-directory-local-to-remote"
    Then the directory should have been moved to the remote host

  Scenario: Recursively copy a directory contents using RSYNC from the localhost to a remote host
    Given a local directory containing multiple files
    When I tell the sheep to work on job "rsync-copy-directory-local-to-remote"
    Then the directory should have been copied to the remote host

  Scenario: Recursively move contents of a directory using RSYNC from remote to local host
    Given a remote directory containing multiple files in the job "rsync-move-directory-remote-to-local"
    When I tell the sheep to work on job "rsync-move-directory-remote-to-local"
    Then the directory should have been moved to the localhost

  Scenario: Recursively copy contents of a directory using RSYNC from remote to local host
    Given a remote directory containing multiple files in the job "rsync-copy-directory-remote-to-local"
    When I tell the sheep to work on job "rsync-copy-directory-remote-to-local"
    Then the directory should have been copied to the localhost

  Scenario: Notify on failed RSYNC transfer
    Given I tell the sheep to work on failing job "rsync-failure"
    Then I am notified the rsync move failed

  Scenario: Move a directory named with special characters
    Given a local directory named with special characters
    Then I should be able to tell the sheep to work on job "rsync-special-chars-directory"

  Scenario: Move a file named with special characters
    Given a local file named with special characters
    Then I should be able to tell the sheep to work on job "rsync-special-chars-file"
