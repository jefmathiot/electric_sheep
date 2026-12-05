Feature: HTTP notifiers
  In order to know whether my backups ran
  As a backup operator
  I want to be notified through webhooks and dead man's switch pings

  Background:
    Given the HTTP capture service has no recorded request

  Scenario: Webhook with the generic payload on success
    Given a local file
    When I tell the sheep to work on job "webhook-success"
    Then the webhook received a "success" payload for the job "webhook-success"

  Scenario: Webhook with the generic payload on failure
    Given I tell the sheep to work on failing job "webhook-failure"
    Then the webhook received a "failed" payload for the job "webhook-failure"

  Scenario: Webhook restricted to failures stays silent on success
    Given a local file
    When I tell the sheep to work on job "webhook-on-failure-success"
    Then the HTTP capture service received no request

  Scenario: Webhook restricted to failures notifies on failure
    Given I tell the sheep to work on failing job "webhook-on-failure-failure"
    Then the webhook received a "failed" payload for the job "webhook-on-failure-failure"

  Scenario: Webhook on change notifies on the first run only
    Given a local file
    When I tell the sheep to work on job "webhook-on-change"
    Then the HTTP capture service received 1 request
    When I tell the sheep to work on job "webhook-on-change"
    Then the HTTP capture service received 1 request

  Scenario: Ping on success
    Given a local file
    When I tell the sheep to work on job "ping-success"
    Then the HTTP capture service received a GET on "/"

  Scenario: Ping on failure
    Given I tell the sheep to work on failing job "ping-failure"
    Then the HTTP capture service received a GET on "/fail"
