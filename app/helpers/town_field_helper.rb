# A town box with suggestions from the first letter (Stimulus city-picker): type "H", pick Hyderabad.
#   strict: true  → only towns from the list are accepted (Ride services search).
#   strict: false → suggestions help with spelling, but any town can be typed (crews abroad, small villages).
# lat/lng: ids of hidden fields to fill with the picked town's map point.
module TownFieldHelper
  def town_field(form, field, strict: false, lat: nil, lng: nil, value: nil, input_data: {}, **options)
    input_id = options[:id] || form.field_id(field)
    list_id = "#{input_id}-suggestions"
    actions = [ input_data.delete(:action), "input->city-picker#search", "focus->city-picker#search",
                "keydown->city-picker#key", "blur->city-picker#later" ].compact.join(" ")
    input = form.text_field(field, **options, id: input_id, value: value || form.object&.try(field),
                            autocomplete: "off", role: "combobox",
                            aria: { autocomplete: "list", expanded: "false", controls: list_id },
                            data: input_data.merge(city_picker_target: "input", action: actions))
    list = tag.ul(id: list_id, role: "listbox", hidden: true, data: { city_picker_target: "list" },
                  class: "absolute left-0 right-0 z-30 mt-1 max-h-72 overflow-auto rounded-lg border border-gray-200 bg-white py-1 text-sm shadow-lg")
    safe_join([
      town_suggestions_once,
      tag.div(safe_join([ input, list ]), class: "relative",
              data: { controller: "city-picker", city_picker_strict_value: strict,
                      city_picker_invalid_value: t("services.route.pick_from_list"),
                      city_picker_lat_value: lat, city_picker_lng_value: lng }.compact)
    ])
  end

  # The town list goes into the page once, however many town boxes it has.
  def town_suggestions_once
    return "".html_safe if @town_suggestions_rendered

    @town_suggestions_rendered = true
    tag.script(json_escape(PlaceLookup.suggestions.to_json).html_safe, type: "application/json", id: "city-suggestions")
  end
end
