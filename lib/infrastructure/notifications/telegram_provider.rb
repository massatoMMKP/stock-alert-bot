require "net/http"
require "openssl"
require "uri"
require "json"
require_relative "notification_provider"
require_relative "../../application/operational_errors"
require_relative "../http/net_http_client"

class TelegramProvider
  include NotificationProvider

  API_URL = "https://api.telegram.org"

  def initialize(token:, chat_id:, http_client: NetHttpClient.new)
    @token = token
    @chat_id = chat_id
    @http_client = http_client
  end

  def send_message(message)
    uri = URI("#{API_URL}/bot#{@token}/sendMessage")

    response = @http_client.post_form(uri, form: { "chat_id" => @chat_id, "text" => message })

    validate_response(response)
  rescue Net::HTTPBadResponse
    raise NotificationInvalidResponseError, cause: nil
  rescue Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout
    raise NotificationTimeoutError, cause: nil
  rescue SocketError, EOFError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    raise NotificationTransportError, cause: nil
  end

  private

  def validate_response(response)
    status = response_status(response)

    unless status == 200
      delay = structured_retry_after(parse_rejection(response.body)) if status == 429
      raise NotificationRejectedError.new(retry_after: delay), cause: nil if delay

      raise NotificationHttpError.new(status: status), cause: nil
    end

    data = JSON.parse(response.body)
    raise NotificationInvalidResponseError, cause: nil unless data.is_a?(Hash)
    return nil if data["ok"] == true
    raise NotificationInvalidResponseError, cause: nil unless data["ok"] == false

    raise NotificationRejectedError.new(retry_after: structured_retry_after(data)), cause: nil
  rescue JSON::ParserError, TypeError
    raise NotificationInvalidResponseError, cause: nil
  end

  def response_status(response)
    code = response.code
    raise NotificationInvalidResponseError, cause: nil unless code.is_a?(String) && code.match?(/\A\d{3}\z/)

    code.to_i
  end

  def parse_rejection(body)
    JSON.parse(body)
  rescue JSON::ParserError, TypeError
    nil
  end

  def structured_retry_after(data)
    return nil unless data.is_a?(Hash) && data["ok"] == false && data["error_code"] == 429

    parameters = data["parameters"]
    return nil unless parameters.is_a?(Hash)

    delay = parameters["retry_after"]
    delay if delay.is_a?(Integer) && delay >= 0
  end
end
