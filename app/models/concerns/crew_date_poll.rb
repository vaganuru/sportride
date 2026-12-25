# The crew's date poll: who answered what, the best date so far, choosing a date,
# handing over the lead, and answer-by reminders.
module CrewDatePoll
  extend ActiveSupport::Concern

  MIN_RIDERS = 2
  REMIND_DAYS_BEFORE = 2
  NUDGE_EVERY = 12.hours

  included do
    scope :due_for_answer_reminder, lambda {
      where(date_chosen_at: nil, answer_reminder_sent_at: nil).where.not(status: "closed")
        .where(answer_by: Date.current..(Date.current + REMIND_DAYS_BEFORE.days))
    }
  end

  # The offered date that was chosen, if the date came from the poll.
  def chosen_option
    return unless date_chosen_at && preferred_date

    crew_date_options.find { |option| option.starts_on == preferred_date }
  end

  # Most "yes", then fewest "no", then the earliest. Nil until someone says yes.
  def best_option
    crew_date_options.select { |option| option.tally["yes"].positive? }
                     .max_by { |option| [ option.tally["yes"], -option.tally["no"], -option.starts_on.jd ] }
  end

  # Members who still owe an answer on at least one offered date, with those dates.
  def missing_answers
    options = crew_date_options.to_a
    return {} if options.empty? || date_chosen_at

    crew_members.includes(:user).leads_first.each_with_object({}) do |member, missing|
      dates = options.reject { |option| option.voted_by?(member) }.map(&:starts_on)
      missing[member] = dates if dates.any?
    end
  end

  def answers_closed?
    answer_by.present? && answer_by < Date.current
  end

  # The chosen date's riders: yes, maybe (not sure), no (not riding this time), none (not answered).
  def chosen_date_answers
    option = chosen_option
    return unless option

    members = crew_members.includes(:user).leads_first.to_a
    groups = members.group_by { |member| option.answer_for(member) || "none" }
    %w[yes maybe no none].index_with { |answer| groups[answer].to_a }
  end

  def not_riding?(member)
    chosen_option&.answer_for(member) == "no"
  end

  # The lead chooses a date. Riders saying yes become the group size while the request can
  # still change. Everyone is told; the team gets a note in the conversation.
  def choose_date!(option, by:)
    yes = option.tally["yes"]
    raise ArgumentError, "too few riders" if yes < MIN_RIDERS

    old_size = group_size
    self.preferred_date = option.starts_on
    self.date_chosen_at = Time.current
    self.group_size = yes if editable?
    save!(validate: false)

    crew_members.includes(:user).each do |member|
      Notifier.crew_date_chosen(member.user, self, by) unless member.user == by
    end
    note_for_team(by) { date_note(option, chosen_date_answers, old_size) } if lead?(by)
  end

  # A rider changed their answer for the chosen date: keep the count right and tell the lead.
  def rider_answer_changed!(member, option, before, after)
    return unless option == chosen_option && before != after

    if editable?
      yes = option.crew_date_votes.reload.count { |vote| vote.answer == "yes" }
      update_columns(group_size: yes, updated_at: Time.current) if yes >= MIN_RIDERS
    end
    Notifier.crew_rider_changed(user, member, option.reload, after) if user && user != member.user
  end

  # The lead hands over to another member: the contact details follow the new lead.
  def hand_over_lead!(new_lead, by:)
    old_lead = lead
    transaction do
      old_lead&.update_columns(role: "member")
      new_lead.update_columns(role: "lead")
      person = new_lead.user
      update_columns(user_id: person.id, name: person.name, email: person.email_address,
                     phone: person.phone.presence || phone, updated_at: Time.current)
    end
    reload
    Notifier.crew_lead_handed(new_lead.user, self, by)
    I18n.with_locale(by.locale.presence || I18n.default_locale) do
      crew_messages.create!(user: by, channel: "team", body: I18n.t("crew.answers.lead_handed_note", name: new_lead.user.name))
    end
  end

  # Answer-by reminders (run by the scheduled tasks).
  def send_answer_reminders!
    missing_answers.each_key { |member| Notifier.crew_answer_reminder(member.user, self) }
    update_columns(answer_reminder_sent_at: Time.current)
  end

  private
    def note_for_team(by)
      I18n.with_locale(by.locale.presence || I18n.default_locale) do
        crew_messages.create!(user: by, channel: "team", body: yield)
      end
    end

    def date_note(option, answers, old_size)
      names = ->(members) { members.map { |m| m.user.name }.join(", ") }
      lines = [ I18n.t("crew.answers.team_note", date: I18n.l(option.starts_on)) ]
      lines << I18n.t("crew.answers.riding", n: answers["yes"].size, names: names.(answers["yes"]))
      lines << I18n.t("crew.answers.maybe_list", names: names.(answers["maybe"])) if answers["maybe"].any?
      lines << I18n.t("crew.answers.not_riding", names: names.(answers["no"])) if answers["no"].any?
      lines << I18n.t("crew.answers.unconfirmed", names: names.(answers["none"])) if answers["none"].any?
      lines << I18n.t("crew.answers.group_size_changed", from: old_size, to: group_size) if old_size != group_size
      lines.join("\n")
    end
end
