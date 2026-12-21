import { useEffect, useMemo, useState } from "react"

const GEAR_LABELS = { helmet: "Helmet", jacket: "Weather jacket", toolkit: "Technical toolkit" }

function Availability({ remaining }) {
  if (remaining === 0) return <span className="text-red-600">unavailable</span>
  return <span className="text-gray-500">{remaining} left</span>
}

export default function BookingWidget({ availabilityUrl, formAction, csrfToken, price, responsibilitiesUrl, policyUrl = "#cancellation-policy", text = {} }) {
  const [data, setData] = useState(null)
  const [loadError, setLoadError] = useState(null)
  const [bikeChoice, setBikeChoice] = useState("own_bike")
  const [bikeId, setBikeId] = useState("")
  const [gearByKind, setGearByKind] = useState({})
  const [notes, setNotes] = useState("")
  const [understood, setUnderstood] = useState(false)

  // Load live seat and stock availability from Rails.
  useEffect(() => {
    let active = true
    fetch(availabilityUrl, { headers: { Accept: "application/json" } })
      .then((response) => {
        if (!response.ok) throw new Error(`HTTP ${response.status}`)
        return response.json()
      })
      .then((json) => active && setData(json))
      .catch(() => active && setLoadError("Couldn't load availability. Refresh the page to try again."))
    return () => { active = false }
  }, [availabilityUrl])

  const gearGroups = useMemo(() => {
    const groups = {}
    for (const item of data?.gear ?? []) {
      groups[item.kind] = groups[item.kind] || []
      groups[item.kind].push(item)
    }
    return groups
  }, [data])

  if (loadError) return <p className="text-sm text-red-700">{loadError}</p>
  if (!data)
    return (
      <div className="space-y-3" aria-busy="true" aria-label="Loading booking options">
        <div className="skeleton h-5 w-2/3" />
        <div className="skeleton h-4 w-1/2" />
        <div className="grid grid-cols-2 gap-2"><div className="skeleton h-14" /><div className="skeleton h-14" /></div>
        <div className="skeleton h-10" />
      </div>
    )

  const gearIds = Object.values(gearByKind).filter(Boolean)
  const availableBikes = data.bikes.filter((bike) => bike.remaining > 0)
  const canSubmit = understood && (bikeChoice === "own_bike" || bikeId !== "")
  const full = data.seats_left === 0

  return (
    <form action={formAction} method="post" className="space-y-5">
      <input type="hidden" name="authenticity_token" value={csrfToken} />
      <input type="hidden" name="ride_request[bike_choice]" value={bikeChoice} />
      <input type="hidden" name="ride_request[accept_terms]" value={understood ? "1" : "0"} />
      <input type="hidden" name="ride_request[rental_bike_id]" value={bikeChoice === "rental" ? bikeId : ""} />
      <input type="hidden" name="ride_request[gear_item_ids][]" value="" />
      {gearIds.map((id) => (
        <input key={id} type="hidden" name="ride_request[gear_item_ids][]" value={id} />
      ))}

      <div>
        <h2 className="text-lg font-bold">Request a place</h2>
        <p className="mt-1 text-sm text-gray-600">
          {full
            ? "This ride is full — your request will join the waitlist."
            : `${data.seats_left} of ${data.capacity} seats left`}
          {data.pending_requests > 0 && ` · ${data.pending_requests} request(s) ahead of you`}
        </p>
        <p className="mt-1 text-sm text-gray-600">
          {price} · {text.payNote ?? "Pay after the organizer confirms your seat (24 hours to pay)."}
        </p>
      </div>

      <fieldset>
        <legend className="label">Your motorcycle</legend>
        <div className="mt-2 grid grid-cols-2 gap-2">
          {[
            ["own_bike", "I'll bring my own bike"],
            ["rental", "Request a rental bike"]
          ].map(([value, label]) => (
            <label
              key={value}
              className={`cursor-pointer rounded-lg border p-3 text-sm font-medium transition duration-200 ease-out active:scale-[0.97] ${
                bikeChoice === value
                  ? "border-brand-500 bg-brand-50 text-brand-700 shadow-sm ring-2 ring-brand-500/20"
                  : "border-gray-300 hover:border-brand-300 hover:bg-gray-50"
              }`}
            >
              <input
                type="radio"
                className="sr-only"
                checked={bikeChoice === value}
                onChange={() => setBikeChoice(value)}
                disabled={value === "rental" && availableBikes.length === 0}
              />
              {label}
              {value === "rental" && availableBikes.length === 0 && (
                <span className="block text-xs text-red-600">none left</span>
              )}
            </label>
          ))}
        </div>

        {bikeChoice === "rental" && (
          <div className="mt-3 space-y-2" style={{ animation: "toast-in 260ms var(--ease-out) both" }}>
            {data.bikes.map((bike) => (
              <label
                key={bike.id}
                className={`flex items-center justify-between rounded-lg border p-3 text-sm transition duration-200 ease-out ${
                  String(bikeId) === String(bike.id) ? "border-brand-500 bg-brand-50" : "border-gray-200 hover:border-gray-300"
                } ${bike.remaining === 0 ? "opacity-60" : "cursor-pointer"}`}
              >
                <span className="flex items-center gap-2">
                  <input
                    type="radio"
                    name="bike_option"
                    className="text-brand-600"
                    value={bike.id}
                    checked={String(bikeId) === String(bike.id)}
                    disabled={bike.remaining === 0}
                    onChange={() => setBikeId(String(bike.id))}
                  />
                  {bike.label}
                </span>
                <Availability remaining={bike.remaining} />
              </label>
            ))}
            <p className="text-xs text-gray-500">
              Licence and eligibility checks for rentals happen outside this prototype.
            </p>
          </div>
        )}
      </fieldset>

      <fieldset>
        <legend className="label">Optional gear (limited, first come, first served)</legend>
        <div className="mt-2 space-y-2">
          {Object.entries(gearGroups).map(([kind, items]) => (
            <div key={kind} className="flex items-center justify-between gap-3 text-sm">
              <span className="font-medium">{GEAR_LABELS[kind] ?? kind}</span>
              <select
                className="rounded-lg border-gray-300 text-sm"
                value={gearByKind[kind] ?? ""}
                onChange={(event) => setGearByKind({ ...gearByKind, [kind]: event.target.value })}
              >
                <option value="">None</option>
                {items.map((item) => (
                  <option key={item.id} value={item.id} disabled={item.remaining === 0}>
                    {item.size ? `Size ${item.size}` : item.name} — {item.remaining === 0 ? "unavailable" : `${item.remaining} left`}
                  </option>
                ))}
              </select>
            </div>
          ))}
        </div>
      </fieldset>

      <div>
        <label className="label" htmlFor="ride_request_notes">Note for the organizer (optional)</label>
        <textarea
          id="ride_request_notes"
          name="ride_request[notes]"
          rows={2}
          maxLength={500}
          className="input"
          value={notes}
          onChange={(event) => setNotes(event.target.value)}
        />
      </div>

      <label className="flex items-start gap-3 rounded-lg bg-amber-50 p-3 text-sm text-amber-900">
        <input
          type="checkbox"
          className="mt-0.5 rounded border-gray-300 text-brand-600"
          checked={understood}
          onChange={(event) => setUnderstood(event.target.checked)}
        />
        <span>
          {text.agreeBefore ?? "I agree to the"}{" "}
          <a href={policyUrl} className="font-semibold underline">{text.policy ?? "cancellation policy and terms"}</a>{" "}
          {text.and ?? "and the"}{" "}
          <a href={responsibilitiesUrl} className="underline">{text.responsibilities ?? "rider responsibilities"}</a>
          {text.agreeAfter ?? ". My seat is confirmed only after the organizer confirms it and I pay."}
        </span>
      </label>

      <button type="submit" className="btn-primary w-full" disabled={!canSubmit}
              data-tip={full ? text.waitlistTip : text.requestTip}>
        {full ? "Join the waitlist" : "Send request"}
      </button>
    </form>
  )
}
