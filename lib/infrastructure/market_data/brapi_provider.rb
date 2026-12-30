require "net/http"
require "openssl"
require "json"
require "uri"
require_relative "market_data_provider"
require_relative "../../application/operational_errors"
require_relative "../http/net_http_client"

class BrapiProvider
  include MarketDataProvider

  API_URL = "https://brapi.dev/api/quote"

  def initialize(http_client: NetHttpClient.new, token: nil)
    @http_client = http_client
    @token = token
  end

  def price_for(ticker)
    uri = URI("#{API_URL}/#{ticker}")
    response = @http_client.get(uri, headers: request_headers)
    status = response_status(response)

    unless status == 200
      retry_after = retry_after_for(response) if status == 429
      raise MarketDataHttpError.new(status: status, retry_after: retry_after), cause: nil
    end

    quote_price(response.body)
  rescue Net::HTTPBadResponse
    raise MarketDataInvalidResponseError, cause: nil
  rescue Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout
    raise MarketDataTimeoutError, cause: nil
  rescue SocketError, EOFError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    raise MarketDataTransportError, cause: nil
  end

  private

  def request_headers
    return {} unless @token

    { "Authorization" => "Bearer #{@token}" }
  end

  def response_status(response)
    code = response.code
    raise MarketDataInvalidResponseError, cause: nil unless code.is_a?(String) && code.match?(/\A\d{3}\z/)

    code.to_i
  end

  def retry_after_for(response)
    value = response["Retry-After"]
    return nil unless value.is_a?(String) && value.match?(/\A\d+\z/)

    value.to_i
  end

  def quote_price(body)
    payload = JSON.parse(body)
    results = payload["results"] if payload.is_a?(Hash)
    raise MarketDataInvalidResponseError, cause: nil unless results.is_a?(Array)
    raise UnknownTickerError, cause: nil if results.empty?

    quote = results.first
    price = quote["regularMarketPrice"] if quote.is_a?(Hash)
    unless price.is_a?(Numeric) && price.finite?
      raise MarketDataInvalidResponseError, cause: nil
    end

    price
  rescue JSON::ParserError, TypeError
    raise MarketDataInvalidResponseError, cause: nil
  end
end
