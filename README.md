# ThumpNation — Rider Membership & Organized Rides (MVP)

Capstone prototype for the ThumpNation charter (Jira project **SMR**, Sprint 1).
Riders become members, browse organization-announced spring/summer rides, and
request a place, bringing their own bike or requesting a rental bike and limited
gear (helmet, jacket, toolkit). Organizers announce rides, manage rental stock and
confirm, waitlist or decline requests in first-come-first-served order.

> **DEMO DATA — SAMPLE ONLY.** Every rider, ride, route, price and stock number is
> fictional. No payments, real rentals, insurance or licence checks are included.

## Tech stack

| Layer | Choice | Why |
|---|---|---|
| Language / framework | Ruby 3.3, **Rails 8.0** | Built-in authentication, `params.expect`, rate limiting, Solid adapters |
| Database | SQLite in development/test, **PostgreSQL in production** (`DATABASE_URL`) | Zero setup locally; managed Postgres (Neon or Supabase) in production |
| Server-rendered UI | **Hotwire**: Turbo Drive, Turbo Streams, Stimulus | Fast multi-page app with almost no custom JS |
| Rich UI island | **React 18**, mounted by a Stimulus controller | The booking widget needs live availability and dependent choices |
| JS bundling | `jsbundling-rails` + **esbuild** (JSX) | Fast, no webpack config |
| CSS | **Tailwind CSS 3** via `cssbundling-rails` + `@tailwindcss/forms` | Consistent styling quickly |
| Real-time | Action Cable + `turbo_stream_from` | Riders see status changes live; organizers see new requests live |
| Auth | Rails 8 auth pattern (`has_secure_password`, signed session cookie) | No extra gem; role: rider / organizer |
| Tests / quality | Minitest, RuboCop (rails-omakase), Brakeman | Rails defaults |
| Real-time (production) | Action Cable `postgresql` adapter | No Redis needed; works across containers |
| Hosting | **Cloudflare Containers** behind a Worker (`cloudflare/`) | Docker image of the Rails app, served on Cloudflare's network |

For later phases: Solid Queue (emails and reminders), Pundit (finer authorization),
Stripe (payments, out of scope for the MVP).

## Run it locally

Requirements: Ruby 3.3+, Node 20+, SQLite 3.

```bash
cd sportride
bin/setup            # bundle install, npm install, build assets, create DB + DEMO seeds, start server
# later:
bin/dev              # Rails + esbuild + Tailwind watchers on http://localhost:3000
```

Demo accounts (password `demo-password`):

- Organizer: `organizer@sportride.test`
- Riders: `alex@sportride.test`, `sam@sportride.test`, `robin@sportride.test`

Reset the demo data at any time with `bin/rails db:seed:replant`.

> If `bundle install` complains about `pg` on your laptop, run
> `bundle config set --local without production` first (Postgres is only used in production).

## Deploy to Render (free)

`render.yaml` defines a free Docker web service in Frankfurt.

1. Create a free PostgreSQL database on [Neon](https://neon.tech) and copy its connection string
   (with `?sslmode=require`).
2. In Render: **New → Blueprint**, pick this GitHub repo, and paste the Neon string when asked
   for `DATABASE_URL`. Render generates `SECRET_KEY_BASE` itself.
3. Wait for the build (first one takes ~5–10 min). Open the `*.onrender.com` URL.

Free services sleep after 15 minutes without traffic; the next visit takes about a minute.

## Deploy to Cloudflare (Containers + PostgreSQL; needs the Workers Paid plan)

How it works: a small Worker (`cloudflare/src/index.ts`) receives every request and forwards
it to a Cloudflare Container running the Rails Docker image (`Dockerfile`). The container
starts on the first request, runs `db:prepare` (migrations; demo seeds on first create),
and stops after 30 minutes without traffic. Data lives in an external PostgreSQL database.

**1. Create a PostgreSQL database.** Cloudflare doesn't host Postgres, so use
[Neon](https://neon.tech) or [Supabase](https://supabase.com) (both have free tiers).
Copy the connection string, e.g.
`postgres://USER:PASSWORD@HOST/thumpnation?sslmode=require`.
If you use a connection *pooler* URL (PgBouncer, transaction mode), also set
`DB_PREPARED_STATEMENTS=false` in the Dockerfile `ENV` or in the Worker's env list.

**2. Install tools.** Docker Desktop (running) and Node 20+. Containers need a Workers
Paid plan.

**3. Set secrets and deploy.**

```bash
cd cloudflare
npm install
npx wrangler login
npx wrangler secret put DATABASE_URL       # paste the Postgres URL
npx wrangler secret put SECRET_KEY_BASE    # paste the output of: openssl rand -hex 64
npx wrangler deploy                        # builds the Docker image, pushes it, deploys
```

Open the `*.workers.dev` URL Wrangler prints. The first request takes up to a minute
while the container boots; later requests are fast.

**4. Custom domain (optional).** In the Cloudflare dashboard: Workers & Pages → thumpnation →
Settings → Domains & Routes. Then set `"APP_HOST": "your.domain"` under `vars` in
`cloudflare/wrangler.jsonc` and deploy again.

**Deploy on every push (optional).** Workers & Pages → thumpnation → Settings → Builds →
connect this GitHub repo, root directory `cloudflare`, deploy command `npx wrangler deploy`,
and add the same two secrets.

## Tests and checks

```bash
bin/rails test
bundle exec rubocop
bundle exec brakeman
```

## How the main rules work

- **Request ≠ booking.** New requests are `pending` until an organizer confirms.
- **First come, first served.** Requests are stamped with `requested_at`. Pending and
  confirmed requests hold rental stock; a request for a sold-out item is refused.
- **Full rides** accept requests onto the **waitlist**. Confirming is blocked when seats
  or stock are fully allocated.
- **Rental stock** is the number of units available *per ride*.
- **Out of scope:** payments, accommodation and stops, insurance, licence verification.

## Where things live

```
app/models/            User, Ride, RentalItem, RideRequest, GearRequest
app/controllers/       Rider-facing controllers + admin/ (organizer area)
app/javascript/        Turbo + Stimulus; components/BookingWidget.jsx (React)
app/views/             ERB + Tailwind; Turbo Stream partials for live updates
db/seeds.rb            DEMO DATA
```

## Jira mapping

| Jira | Feature |
|---|---|
| SMR-34 | App setup (Rails 8, Tailwind, esbuild + React, Hotwire) |
| SMR-35 | Member sign-up / sign-in |
| SMR-36 | Ride listings + organizer ride management |
| SMR-37 | Ride request with own-bike/rental and gear (React widget) |
| SMR-38 | Organizer request review with live Turbo updates |
| SMR-39 | Demo seeds, responsibilities page, tests |
