require "net/http"

class NetHttpClient
  def initialize(http_class: Net::HTTP, open_timeout: 5, write_timeout: 5, read_timeout: 10)
    @http_class = http_class
    @open_timeout = open_timeout
    @write_timeout = write_timeout
    @read_timeout = read_timeout
  end

  def get(uri, headers: {})
    request = Net::HTTP::Get.new(uri, headers)
    connection_for(uri).request(request)
  end

  def post_form(uri, form:)
    request = Net::HTTP::Post.new(uri)
    request.set_form_data(form)
    connection_for(uri).request(request)
  end

  private

  def connection_for(uri)
    connection = @http_class.new(uri.host, uri.port)
    connection.use_ssl = uri.scheme == "https"
    connection.open_timeout = @open_timeout
    connection.write_timeout = @write_timeout
    connection.read_timeout = @read_timeout
    connection.max_retries = 0
    connection
  end
end
