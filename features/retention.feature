Feature: Retention
  In order to limit the storage used by my backups
  As a backup operator
  I want old backups pruned at the destination after a transfer

  Scenario Outline: Keep the last backups
    Given a local file
    And the remote job directory "retention-<protocol>-last" contains old backups of the file
    When I tell the sheep to work on job "retention-<protocol>-last"
    Then the new backup and the newest old backup should remain on the remote host
    And the older backups should have been pruned
    And the unrelated files should remain on the remote host

    Examples:
      | protocol |
      | scp      |
      | rsync    |

    Examples:
      | protocol |
      | sftp     |

  Scenario Outline: Keep daily backups
    Given a local file
    And the remote job directory "retention-<protocol>-daily" contains old backups of the file
    When I tell the sheep to work on job "retention-<protocol>-daily"
    Then the latest backup of each of the last days should remain on the remote host
    And the unrelated files should remain on the remote host

    Examples:
      | protocol |
      | scp      |
      | rsync    |

    Examples:
      | protocol |
      | sftp     |
