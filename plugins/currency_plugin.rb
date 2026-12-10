require 'cinch'
require 'net/http'
require 'json'

class CurrencyPlugin
  include Cinch::Plugin

  self.prefix = '.'

  # Define command patterns
  match /e ([0-9]+\.?[0-9]*) ([A-Za-z]{3}) ([A-Za-z]{3})/, method: :exchange, group: :exchange_group
  match /e ([0-9]+\.?[0-9]*) ([A-Za-z]{3}) to ([A-Za-z]{3})/, method: :exchange, group: :exchange_group
  match /e$/, method: :help, group: :exchange_group
  match /e /, method: :help, group: :exchange_group

  # Tried in order. Both take amount/from/to and answer with the same JSON.
  ENDPOINTS = %w[
    https://api.frankfurter.dev/v1/latest
    https://allratestoday.com/api/compat/frankfurter/latest
  ].freeze

  # Method to handle currency exchange commands
  def exchange(m, amount, from_currency, to_currency)
    from_currency = from_currency.upcase
    to_currency = to_currency.upcase

    begin
      data = fetch_rates(amount, from_currency, to_currency)

      if data['rates'] && data['rates'][to_currency]
        converted_amount = data['rates'][to_currency]
        m.reply "#{amount} #{from_currency} = #{converted_amount} #{to_currency}"
      else
        m.reply "Unable to perform conversion. Please check your currencies."
      end
    rescue StandardError => e
      m.reply "Error during exchange: #{e.message}"
    end
  end

  # Method to display help information
  def help(m)
    m.reply 'Money exchange: .e [AMOUNT] [FROM_CURRENCY] [TO_CURRENCY], e.g. .e 50 USD EUR'
  end

  private

  # The next endpoint is only asked when the previous one cannot answer.
  # 404 and 422 are answers: the currency is unknown.
  def fetch_rates(amount, from_currency, to_currency)
    error = nil

    ENDPOINTS.each do |endpoint|
      uri = URI("#{endpoint}?amount=#{amount}&from=#{from_currency}&to=#{to_currency}")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        http.get(uri.request_uri)
      end
      return {} if response.is_a?(Net::HTTPNotFound) || response.is_a?(Net::HTTPUnprocessableEntity)
      return JSON.parse(response.body) if response.is_a?(Net::HTTPSuccess)

      error = "HTTP #{response.code}"
    rescue StandardError => e
      error = e.message
    end

    raise error
  end
end
