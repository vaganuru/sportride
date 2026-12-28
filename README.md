# ThumpNation: Biker's Virtual Club

Organised group motorcycle rides, starting in India. Members join for free, find a ride, request a seat with
their own bike or a rental, pay by UPI once the organiser confirms, and share photos and stories afterwards.
Crews can also plan private rides together.

**Live prototype:** https://sportride.onrender.com · **Backlog:** Jira project SMR · **Plan:** Notion capstone charter

> **Sample data.** Rides, partner businesses and insurance shown in the app are sample data for the capstone.
> Real partners, insurers and a legal review are planned before the production launch (after 23 January 2027).

## What the app does

**For riders**
- **Membership:** free, for lifetime. Sign-up asks only for what's needed: name, email, riding experience and,
  optionally, "What do you ride?". The bike field recognises about 50 makes ("RE Classic 350" → "Royal Enfield
  Classic 350"); a "My bike isn't in the list" box saves any other bike as typed.
- **Email confirmation:** new members click a link in an email to activate their account (once email sending is set
  up; see Settings).
- **Rides:** list with price-tag map pins and "rides near me"; ride page with route map (start/finish flags,
  numbered stops, direction of travel), services along the route, inclusions, cancellation table and insurance.
- **Request a seat:** own bike or rental bike plus gear. Seats are confirmed in request order; full rides go to a
  waitlist. Riders save an emergency contact (and, with consent, blood group, allergies, conditions) once before
  their first request.
- **Payment:** UPI only for rides in India. After confirmation the rider sees the amount, a one-tap UPI button,
  a QR code (for computers) and their booking number for the payment note. 24 hours to pay; unpaid seats go to
  the waitlist automatically. The organiser marks the payment received and the rider gets a booking slip.
- **Cancel / refund:** by the ride's cancellation table; full refund if the organiser cancels or postpones.
- **Save for offline:** keeps a ride page on the phone for routes with no signal.
- **Private rides (crews):** plan with friends, vote on dates, crew chat, turn the plan into a private ride,
  "ride again".
- **After the ride:** reviews, photos and ride stories.
- **Help:** FAQ, WhatsApp button, Contact page, About, Responsibilities, Privacy and Terms.
- **10 languages:** India (English, Hindi, Telugu, Tamil, Kannada, Marathi) and Europe (English, German,
  Italian, French, Spanish). Dates are always DD-MM-YYYY.

**For organisers (admin, `/admin`)**
- Create and announce rides, routes, stops, rental stock, prices, insurance and cancellation policies.
- Review requests live, confirm / waitlist / decline, mark payments, record refunds.
- Emergency sheet per ride (organisers only; never on the shared booking slip).
- Ride services (partners): stays, food, fuel, mechanics, rentals, medical help; partner applications come in
  from the Contact page.

## Tech stack

| Layer | Choice |
|---|---|
| Framework | Ruby 3.3, Rails 8 (built-in authentication, rate limiting, `generates_token_for`) |
| Database | SQLite in development/test, PostgreSQL in production (Neon) |
| UI | Hotwire (Turbo, Stimulus), Tailwind CSS 3, one React island (booking widget) via esbuild |
| Maps | Leaflet with OpenStreetMap and OpenTopoMap (terrain) tiles |
| Real-time | Action Cable + Turbo Streams (request status, crew chat) |
| Email / SMS / WhatsApp | Resend (email) and Twilio (SMS, WhatsApp), called over HTTPS |
| Payments | UPI deep link and QR code (`rqrcode`); no payment gateway |
| Scheduled jobs | GitHub Actions calls `POST /scheduled-tasks` every 10 minutes |
| Hosting | Render (Docker, Frankfurt), free plan |
| Quality | Minitest (100+ tests), Brakeman; CI on every push (`.github/workflows/ci.yml`) |

## Settings (Render → Environment)

| Setting | What it does | Needed? |
|---|---|---|
| `DATABASE_URL` | Neon PostgreSQL connection string | Yes |
| `SECRET_KEY_BASE` | Rails secret (Render generates it) | Yes |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | Creates or updates the admin account on each deploy (`bin/rails admin:ensure`, run at start-up) | Yes |
| `APP_URL` | Base URL used in email links (default `https://sportride.onrender.com`) | When the domain changes |
| `SUPPORT_EMAIL`, `SUPPORT_PHONE` | Shown on the Contact page and in the footer | Recommended |
| `SUPPORT_WHATSAPP` | Turns on the WhatsApp buttons (international format) | Recommended |
| `PAYMENT_UPI_ID` | UPI ID for rides in India (default `9346185196@axisbank`) | Optional |
| `RESEND_API_KEY`, `MAIL_FROM` | Email sending; also switches on email confirmation at sign-up. Set only after the domain is verified in Resend | For email |
| `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_SMS_FROM`, `TWILIO_WHATSAPP_FROM` | SMS and WhatsApp notifications | Optional |
| `TURNSTILE_SITE_KEY`, `TURNSTILE_SECRET_KEY` | Cloudflare CAPTCHA on sign-up and sign-in | Recommended before launch |
| `HERO_VIDEO_URL`, `HERO_IMAGE_URL` | Real video or photo behind the homepage headline | Optional |

Without a setting, its feature switches off quietly (for example, no WhatsApp button, or notifications shown
in the app only). Never commit these values to the repository.

## Run it locally

Requirements: Ruby 3.3+, Node 20+, SQLite 3.

```bash
bin/setup     # installs gems and packages, builds assets, creates the database with sample data
bin/dev       # Rails + esbuild + Tailwind watchers on http://localhost:3000
```

Sample accounts (password `demo-password`): organiser `organizer@sportride.test`; riders
`alex@sportride.test`, `sam@sportride.test`, `robin@sportride.test`.
Reset the sample data with `bin/rails db:seed:replant`.

If `bundle install` complains about `pg`, run `bundle config set --local without production` first.

## Deploy (Render)

`render.yaml` defines the Docker web service. Deploys are manual:
Render dashboard → sportride → **Manual Deploy → Clear build cache & deploy** (a plain deploy has served a stale
build before). Migrations and `admin:ensure` run when the app starts (`bin/docker-entrypoint`). Check CI first: `gh run list -R vaganuru/sportride -L 1`.

**Scheduled jobs.** `.github/workflows/scheduled-tasks.yml` calls `POST /scheduled-tasks` every 10 minutes. It
releases seats not paid within 24 hours (and offers them to the waitlist), sends ride reminders and story
invites, and keeps the free Render service awake. Every job is safe to repeat. GitHub pauses scheduled workflows
after 60 days without repository activity; any commit restarts them.

## Tests and checks

```bash
bin/rails test
bundle exec brakeman
```

Personal data (phone numbers, emergency contacts, medical and insurance details, chat messages) is filtered
from the logs: `config/initializers/filter_parameter_logging.rb`.

## Translations

Each feature has its own locale files (`config/locales/<feature>.<lang>.yml`, for example `verify.hi.yml`).
When adding text, add the key in all 10 languages; placeholders such as `%{name}` must match across languages.
Privacy, Terms and Responsibilities are in English, with a note in the other languages.

## Where things live

```
app/models/              User, Ride, RideRequest, RentalItem, Partner, RideStop, GroupEnquiry, CrewMember, …
app/controllers/         Rider-facing controllers, admin/ (organiser area), scheduled_tasks, email_verifications
app/javascript/          Stimulus controllers, maps/leaflet_setup.js, components/BookingWidget.jsx
app/views/               ERB + Tailwind; shared/_ride_scene (homepage animation), pages/ (About, Contact, legal)
config/locales/          10 languages, one set of files per feature
db/seeds.rb, db/demo_*   Sample data
.github/workflows/       CI and scheduled tasks
```

## Before the production launch (India team)

1. Paid hosting in Singapore, paid Neon database with backups, custom domain `thumpnation.in` (then set `APP_URL`).
2. Email (Resend, domain verified), CAPTCHA and, optionally, Twilio.
3. Replace sample rides, partners and insurance with real ones; remove the "Demo data" banner.
4. Reset all passwords and keys; one organiser account per team member.
5. Legal review of Privacy, Terms and consent wording (DPDP Act); IRDAI-registered partner for insurance.
6. Optional: a payment gateway (Cashfree or Razorpay) to confirm payments automatically.
7. For heavy map use: a tile provider with an API key (for example MapTiler).

## Town data

The town boxes (Ride services, private rides, partners) search every Indian city and town in
`config/india_places.tsv` (about 6,400), plus our riding stops in `config/indian_places.yml`.
The list is built by `script/build_india_places.py` from
[GeoNames](https://www.geonames.org/) (CC BY 4.0, via the npm package `all-the-cities`) and
[countries-states-cities-database](https://github.com/dr5hn/countries-states-cities-database) (ODbL 1.0).
Both need a credit line, which is on the Ride services page.

## Sample accounts

The sample organizer and riders (`…@sportride.test`) are for testing. Locally their password is
`demo-password`. On the live site it comes from the `DEMO_PASSWORD` setting on Render (never from the
code, which is public). Without that setting they get a random password nobody knows.

