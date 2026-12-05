Feature: Redis Dump
  In order to backup my data
  As a backup operator
  I want to dump my Redis instance

  Scenario: Create a dump
    Given I tell the sheep to work on job "redis-dump"
    Then a Redis dump should have been created on the remote host

  Scenario: Redis server is unreachable
    Given I tell the sheep to work on failing job "redis-dump-unreachable"
    Then I am notified the Redis dump failed
