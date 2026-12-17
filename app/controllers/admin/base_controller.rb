module Admin
  class BaseController < ApplicationController
    before_action :require_organizer

    private
      def require_organizer
        redirect_to root_path, alert: "That area is for ride organizers only." unless Current.user&.organizer?
      end
  end
end
