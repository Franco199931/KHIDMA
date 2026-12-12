# KHIDMA — Supabase setup

KHIDMA uses Supabase Auth with **email + password** for customers and artisans. The browser uses only the project's publishable key; never expose a service-role secret.

## Database setup

1. In Supabase → SQL Editor, run `schema.sql` if you have not already created the application tables.
2. Then run `auth_setup.sql`. This installs a database trigger that creates the matching `profiles` row whenever a new Auth user is created. For artisan accounts it also creates an inactive `artisan_profiles` row.
3. Run `requests_access.sql` after the first two scripts. It updates request access rules so active artisans can see only new requests matching their profession and city, and can claim a matching request.
4. Run `public_artisans.sql` to enable the homepage directory of approved artisans. It exposes only name, profession, city, bio, and starting price; phone numbers remain private.
4. Keep artisan profiles inactive until you have reviewed and approved them. The public listing policy exposes only active artisan profiles.

5. Run `admin_dashboard.sql` after the other scripts. The script grants the owner role only to the existing Auth account `omarrouas25@gmail.com`. If that account has not registered yet, create it first, then run the script again.
6. Sign in with the owner account and open the personal space to use the administration dashboard. The owner can grant partner access only to an email that has already registered for KHIDMA. Partners can manage the dashboard but cannot grant or revoke partner access.
7. Do not add admin status in frontend code or expose a service-role key. Admin permissions are enforced by database functions and Row Level Security.


## Authentication settings

1. In Supabase → Authentication → Providers, make sure **Email** is enabled.
2. Choose whether to require email confirmation. If enabled, users must click the confirmation link before they can sign in.
3. In Authentication → URL Configuration, set the Site URL to your published KHIDMA site, for example `https://franco199931.github.io/KHIDMA/`, and add that exact URL to the allowed redirect URLs.
4. The KHIDMA frontend uses `supabase/config.js` for the project URL and publishable key. The publishable key is intended for browser use; never put a `service_role` or secret key in this file.

## Current implementation status

- Email/password customer and artisan signup forms are connected to Supabase Auth.
- Email/password sign-in and sign-out are connected.
- A database trigger creates each user's private profile row; artisan signup also creates a pending/inactive artisan profile.
- Customer service requests are inserted into `service_requests` and are tied to the signed-in customer account.
- The customer dashboard reads requests from Supabase; no phone-number lookup or browser-local request storage is used for new requests.
- Active artisans can read only new requests matching their approved profession and city. They can claim a matching request, which assigns it to their account and changes its status to `accepted`.
- Artisan accounts remain inactive until manually approved. The homepage public artisan directory uses `get_public_artisans()` from `public_artisans.sql` and lists only approved active accounts.
- Existing requests previously saved in browser `localStorage` are not migrated automatically.

## Security notes

- Row Level Security remains enabled on application tables.
- The database trigger is responsible for creating profile rows; the browser does not receive elevated database credentials.
- Never expose a Supabase `service_role` secret in frontend code.
- Before production, add rate limiting/abuse protection, review account-role onboarding, and test with separate customer and artisan accounts.


## Tangier live artisan map

5. Run `tangier_live_map.sql` in Supabase after the existing schema and auth setup. It creates a private presence table and a customer-only RPC for online artisans in Tangier.

- Add the map to the site using OpenStreetMap tiles and Leaflet (no map API key required).
- An active artisan must explicitly press **Activer ma présence** and allow browser location access. The browser tab must remain open for location updates.
- The map is restricted to Tangier coordinates and artisans whose approved profile city is Tanger/Tangier/طنجة.
- Customer accounts can see current artisan markers; stale presence is hidden after two minutes. Artisans can stop sharing at any time.
- Exact live locations are not exposed to anonymous visitors. Customers must sign in to see the live map.
- Browser geolocation requires HTTPS; GitHub Pages provides HTTPS.
