class NotificationsController < ApplicationController
  def index
    @notifications = Current.user.notifications.recent.limit(50)
  end

  # Opening a notification marks it read and goes to the page it is about.
  def show
    notification = Current.user.notifications.find(params[:id])
    notification.mark_read!
    redirect_to url_from(notification.url) || notifications_path
  end

  def read_all
    Current.user.notifications.unread.find_each(&:mark_read!)
    redirect_to notifications_path, notice: t("notifications.all_read"), status: :see_other
  end
end
