class NotificationDeliveryJob < ApplicationJob
  queue_as :default

  def perform(notification)
    NotificationChannels.deliver(notification)
  end
end
