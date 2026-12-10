require 'spec_helper'
require 'cinch'
require_relative '../../plugins/currency_plugin'

RSpec.describe CurrencyPlugin do
  let(:plugin) { described_class.allocate }
  let(:message) { double('message', reply: nil) }
  let(:query) { '?amount=50&from=USD&to=EUR' }
  let(:primary) { "#{described_class::ENDPOINTS[0]}#{query}" }
  let(:backup) { "#{described_class::ENDPOINTS[1]}#{query}" }
  let(:body) { { amount: 50, base: 'USD', date: '2026-12-09', rates: { EUR: 45.96 } }.to_json }

  it 'replies with the converted amount' do
    stub_request(:get, primary).to_return(status: 200, body: body)

    expect(message).to receive(:reply).with('50 USD = 45.96 EUR')
    plugin.exchange(message, '50', 'usd', 'eur')
  end

  it 'asks the second endpoint when the first one fails' do
    stub_request(:get, primary).to_timeout
    stub_request(:get, backup).to_return(status: 200, body: body)

    expect(message).to receive(:reply).with('50 USD = 45.96 EUR')
    plugin.exchange(message, '50', 'usd', 'eur')
  end

  it 'does not ask the second endpoint about an unknown currency' do
    stub_request(:get, primary).to_return(status: 404, body: '{"message":"not found"}')

    expect(message).to receive(:reply).with(/Unable to perform conversion/)
    plugin.exchange(message, '50', 'usd', 'eur')
    expect(a_request(:get, backup)).not_to have_been_made
  end

  it 'reports an error when both endpoints fail' do
    stub_request(:get, primary).to_return(status: 301, body: '<html></html>')
    stub_request(:get, backup).to_return(status: 503)

    expect(message).to receive(:reply).with('Error during exchange: HTTP 503')
    plugin.exchange(message, '50', 'usd', 'eur')
  end
end
