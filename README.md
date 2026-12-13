# KHIDMA

**KHIDMA** is a bilingual (Arabic/French), mobile-friendly Moroccan services marketplace prototype, launching in Tangier.

## Live website

https://franco199931.github.io/KHIDMA/

## Product scope

- Customers can discover approved service providers and submit service requests.
- Artisans create accounts and profiles; new artisan profiles remain inactive until admin approval.
- Requests are matched by city and service category.
- Artisans can claim eligible requests and send MAD price offers.
- Customers can accept or decline offers; the accepted price is saved on the request.
- Customers and assigned artisans can communicate through a private, request-based in-app chat.
- Artisans can define weekly availability and customers can request scheduled appointments.
- Approved artisans can opt in to live location sharing in Tangier; sharing can be stopped at any time.
- Customers can review completed services.
- Admin dashboard supports artisan approval and partner access management.

## Technology

- Static frontend: HTML, CSS and JavaScript.
- Hosting: GitHub Pages.
- Backend: Supabase Auth, PostgreSQL, Row Level Security, RPC functions and Storage.
- Map: Leaflet with OpenStreetMap tiles.

## Repository structure

- `index.html` — public website and customer/artisan interfaces.
- `supabase/config.js` — public Supabase project URL and publishable key.
- `supabase/*.sql` — database schema, access rules, booking, chat, map and administration setup.
- `.github/workflows/validate.yml` — JavaScript syntax and HTML quality checks.

## Local preview

Open `index.html` in a browser for the static interface. For Auth, database, Storage, geolocation and chat features, configure the Supabase project and serve the site over HTTPS or localhost.

## Security principles

- Never place a Supabase service-role or secret key in frontend files.
- Keep Row Level Security enabled on exposed tables.
- Approve artisan accounts before publishing them.
- Request and live-location data are protected by database policies and RPC checks.
- Do not treat a passing syntax/HTML check as an end-to-end production test.

## Before public launch

Complete separate customer/artisan end-to-end tests, review privacy and terms with the business owner/legal adviser, configure leaked-password protection and rate limiting in Supabase Auth, verify email redirect settings, and connect the final custom domain.
