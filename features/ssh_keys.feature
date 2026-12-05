Feature: SSH key types
  In order to connect to my hosts whatever the key format
  As a backup operator
  I want Electric Sheep to authenticate using both Ed25519 and RSA private keys

  Background:
    Given I'm working on configuration "Sheepfile.ssh_keys"

  Scenario: Authenticate using an Ed25519 key
    Given a local file
    When I tell the sheep to work on job "ssh-ed25519"
    Then the file should have been copied to the remote host

  Scenario: Authenticate using an RSA key
    Given a local file
    When I tell the sheep to work on job "ssh-rsa"
    Then the file should have been copied to the remote host
