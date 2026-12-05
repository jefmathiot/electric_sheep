Feature: age encryption
  In order to protect my backups
  As a backup operator
  I want to encrypt files with age on the remote host

  Scenario: Encrypt a file and decrypt it locally
    Given a remote file containing private data in the job "age-encrypt"
    When I tell the sheep to work on the job
    Then the file should have been encrypted with age
    And I should be able to decrypt it with the age private key

  Scenario: Encryption without recipient
    Given I tell the sheep to work on failing job "age-encrypt-no-recipient"
    Then the output should match /requires at least one of the "recipients"/
