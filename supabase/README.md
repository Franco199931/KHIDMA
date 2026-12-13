# KHIDMA — Supabase setup

KHIDMA uses Supabase Auth with **email + password** for customers and artisans. The browser uses only the project's publishable key; never expose a service-role secret.

## Database setup

Run the SQL files in this order in Supabase → SQL Editor. Each script is stored in this repository under `supabase/`.

1. `schema.sql` — creates profiles, artisan profiles, and service requests with Row Level Security.
2. `auth_setup.sql` — creates a private profile automatically after signup.
3. `requests_access.sql` — lets approved artisans discover matching new requests and claim them.
4. `public_artisans.sql` — publishes only approved artisan profile details.
5. `artisan_reviews.sql` — creates customer reviews and rating statistics.
6. `admin_dashboard.sql` — creates the owner/partner administration system. The owner is the already-registered Auth account `omarrouas25@gmail.com`. Do not rerun the owner bootstrap unless needed.
7. `booking_chat.sql` — creates weekly availability, appointment timestamps, price offers, and private request messages.
8. `mandatory_booking_fields.sql` — validates Moroccan phone numbers, address, details, and appointment date/time.
9. `production_booking_safeguards.sql` — validates artisan/service/city matching, enforces the artisan's available appointment window, prevents double-booking, and allows reviews only after a request is completed.
10. `tangier_live_map.sql` — creates opt-in live artisan presence for Tangier.
11. `access_controls.sql` — applies the final customer-edit and artisan-profile update permissions.
12. `assigned_artisan_contact.sql` — provides the customer-only assigned artisan name/profession lookup without exposing phone numbers.

**Important:** if earlier scripts have already been run, do not blindly rerun everything. Run only the missing scripts, in the order above. In particular, the booking UI depends on `booking_chat.sql`, `mandatory_booking_fields.sql`, and `production_booking_safeguards.sql`. The final safeguards migration assumes the tables from the earlier scripts already exist. It also revokes direct SELECT access to request phone numbers; customers retrieve only their own request phone through a protected RPC, while artisan/customer communication stays in KHIDMA.

Keep artisan profiles inactive until an administrator has reviewed and approved them. Never add admin status in frontend code or expose a Supabase `service_role` secret. Admin permissions are enforced by database functions and Row Level Security.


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
