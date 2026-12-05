require 'json'
require 'net/http'

module HookService
  def hook_uri(path = '/requests')
    URI("http://127.0.0.1:#{ENV.fetch('HOOK_PORT', '8099')}#{path}")
  end

  def hook_requests
    JSON.parse(Net::HTTP.get(hook_uri))
  end
end
World(HookService)

Given(/^the HTTP capture service has no recorded request$/) do
  Net::HTTP.start('127.0.0.1', hook_uri.port) do |http|
    http.request(Net::HTTP::Delete.new('/requests'))
  end
  expect(hook_requests).to eq([])
end

Then(/^the HTTP capture service received no request$/) do
  expect(hook_requests).to eq([])
end

Then(/^the HTTP capture service received (\d+) requests?$/) do |count|
  expect(hook_requests.size).to eq(count.to_i)
end

Then(/^the HTTP capture service received a GET on "(.*?)"$/) do |path|
  requests = hook_requests
  expect(requests.size).to eq(1)
  expect(requests.first).to include('method' => 'GET', 'path' => path)
end

Then(/^the webhook received a "(.*?)" payload for the job "(.*?)"$/) do |status, job|
  requests = hook_requests
  expect(requests.size).to eq(1)
  expect(requests.first).to include('method' => 'POST', 'path' => '/webhook')
  payload = JSON.parse(requests.first['body'])
  expect(payload['status']).to eq(status)
  expect(payload['job'].to_s.downcase).to eq(job)
  expect(payload['text']).to be_a(String)
end
