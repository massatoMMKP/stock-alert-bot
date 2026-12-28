class NotificationError < StandardError; end

class NotificationTransportError < NotificationError
  def initialize
    super(error_message)
  end

  private

  def error_message
    "Notification transport failed"
  end
end

class NotificationTimeoutError < NotificationTransportError
  private

  def error_message
    "Notification request timed out"
  end
end

class NotificationHttpError < NotificationError
  attr_reader :status

  def initialize(status:)
    @status = Integer(status, exception: false)
    super("Notification request failed with HTTP status #{@status}")
  end
end

class NotificationRejectedError < NotificationError
  attr_reader :retry_after

  def initialize(retry_after: nil)
    @retry_after = Integer(retry_after, exception: false)
    super("Notification was rejected")
  end
end

class NotificationInvalidResponseError < NotificationError
  def initialize
    super("Notification response was invalid")
  end
end
