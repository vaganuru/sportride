# "Already have a crew? Bring them." — private group ride requests.
# Sending one needs a (free) account: the sender becomes the crew lead and gets a crew page
# with an invite link for the rest of the group.
class GroupEnquiriesController < ApplicationController
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> { redirect_to new_group_enquiry_path, alert: t("group_enquiries.too_many") }

  def new
    @enquiry = GroupEnquiry.new(phone: Current.user.phone, group_size: 6, days: 3, riding_style: "mixed",
                                region: User.region_for_locale(I18n.locale) || "india")
    if (previous = previous_crew)
      @enquiry.assign_attributes(previous.ride_again_attributes.merge(ride_again_of: previous))
    end
  end

  def create
    @enquiry = GroupEnquiry.new(enquiry_params.except(:ride_again_of_token)
                                              .merge(user: Current.user, name: Current.user.name,
                                                     email: Current.user.email_address, ride_again_of: previous_crew))
    if @enquiry.save
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  # The crew lead (or an organiser) can change the request until the plan is accepted.
  # What changed is posted in the conversation with the ThumpNation team, so organisers see it.
  def edit
    @enquiry = editable_enquiry or return
  end

  def update
    @enquiry = editable_enquiry or return
    before = summary_values(@enquiry)
    @enquiry.assign_attributes(enquiry_params.except(:ride_again_of_token))
    if @enquiry.save(context: %i[update request_details])
      changes = summary_values(@enquiry).filter_map { |label, value| "#{label}: #{before[label].presence || "—"} → #{value.presence || "—"}" if before[label] != value }
      if changes.any?
        @enquiry.crew_messages.create!(channel: "team", user: Current.user,
                                       body: "#{t("crew.wizard.changed_note")}\n#{changes.join("\n")}")
      end
      redirect_to crew_path(@enquiry.crew_token), notice: t("crew.wizard.updated")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def editable_enquiry
      enquiry = GroupEnquiry.find_by!(crew_token: params[:token])
      allowed = enquiry.lead?(Current.user) || Current.user.organizer?
      if !allowed || !enquiry.editable?
        redirect_to crew_path(enquiry.crew_token), alert: t(allowed ? "crew.wizard.locked" : "crew.not_allowed")
        return nil
      end
      enquiry
    end

    # Human-readable request details, to list what changed.
    def summary_values(enquiry)
      {
        t("group_enquiries.phone") => enquiry.phone.to_s,
        t("group_enquiries.group_size") => enquiry.group_size.to_s,
        t("crew.form.pillions") => enquiry.pillions.to_s,
        t("crew.form.rental_bikes") => enquiry.rental_bikes.to_s,
        t("crew.form.start_date") => enquiry.preferred_date ? I18n.l(enquiry.preferred_date) : "",
        t("crew.form.days") => enquiry.days.to_s,
        t("crew.form.flexible") => enquiry.flexible_dates ? "✓" : "✗",
        t("crew.form.start_city") => enquiry.start_city.to_s,
        t("crew.form.style") => enquiry.riding_style ? t("crew.style.#{enquiry.riding_style}") : "",
        t("crew.form.budget") => enquiry.budget_band.present? ? enquiry.budget_label : "",
        t("crew.form.stay") => enquiry.stay.present? ? t("crew.stay.#{enquiry.stay}") : "",
        t("group_enquiries.route_idea") => enquiry.route_idea.to_s
      }
    end

    # "Ride again": only someone who was in that crew can start a new ride from it.
    def previous_crew
      token = params[:again].presence || params.dig(:group_enquiry, :ride_again_of_token).presence
      crew = token && GroupEnquiry.find_by(crew_token: token)
      crew if crew&.member_for(Current.user)
    end

    def enquiry_params
      params.expect(group_enquiry: %i[phone group_size pillions rental_bikes preferred_date days flexible_dates
                                      start_city start_lat start_lng region riding_style budget_band stay route_idea
                                      ride_again_of_token])
    end
end
