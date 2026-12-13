# KHIDMA — Supabase setup

KHIDMA uses Supabase Auth (email/password), PostgreSQL, Row Level Security, RPC functions and Storage. The browser must use only the project's publishable key. Never expose a service-role or secret key.

## Database setup

For a fresh project, run the SQL files in this order in Supabase → SQL Editor:

1. `schema.sql` — core profiles, artisan profiles and service requests.
2. `auth_setup.sql` — creates a private profile after signup.
3. `requests_access.sql` — matching and claiming requests by approved service and city.
4. `public_artisans.sql` — public directory for approved artisans.
5. `artisan_reviews.sql` — customer reviews and rating statistics.
6. `admin_dashboard.sql` — owner/partner administration. Bootstrap the owner only once.
7. `booking_chat.sql` — weekly availability, appointment timestamps, price offers and private messages.
8. `mandatory_booking_fields.sql` — validates required booking information.
9. `production_booking_safeguards.sql` — appointment validation, availability checks and double-booking protection.
10. `tangier_live_map.sql` — opt-in live artisan presence for Tangier.
11. `access_controls.sql` — final customer-edit and artisan-profile permissions.
12. `assigned_artisan_contact.sql` — customer-only assigned artisan details without exposing phone numbers.

Do not blindly rerun setup scripts on an existing database. The live project already has its setup scripts and subsequent production migrations applied; inspect the current schema before applying anything.

## Authentication settings

Before public launch, verify these settings manually in Supabase → Authentication:

1. Enable the Email provider and decide whether email confirmation is required.
2. Set the Site URL and allowed redirect URLs to the final production domain (update them again when the site moves off GitHub Pages).
3. Enable Secure email change, Secure password change, and Require current password when updating.
4. Set the backend minimum password length to at least 8 characters. The signup form also enforces 8 characters, but backend enforcement is authoritative.
5. Configure sensible rate limits and CAPTCHA/abuse protection before opening public registration.
6. Leaked Password Protection is a Pro-plan-and-above feature. The current Free plan cannot enable it; this warning remains until the project is upgraded. This does not mean existing passwords have been leaked.

## Frontend configuration

`supabase/config.js` contains the Supabase project URL and browser-safe publishable key. These values are intended for the frontend. Never commit a service-role key or any secret.

## Security and privacy

- Row Level Security is enabled on application tables.
- Admin access is checked in database functions and policies, not trusted from frontend state.
- Artisan profiles remain inactive until reviewed and approved.
- Public directory functions return only approved public profile fields.
- Customer phone numbers are not published in the artisan directory; request phone access is restricted to the owning customer.
- Request chat is limited to the customer and assigned artisan after acceptance.
- Live location is opt-in, restricted to active Tangier artisans, and can be stopped by the artisan. Stale presence is hidden.
- The artisan photo bucket is public for approved profile display; upload/update/delete is restricted to the owner's folder and artisan role.

## Tangier live map

- Uses Leaflet and OpenStreetMap tiles (no paid map key required).
- An active artisan explicitly starts presence sharing and grants browser geolocation permission.
- The browser tab must remain open for location refreshes.
- The map is restricted to Tangier and customers must be signed in.
- HTTPS is required for browser geolocation; GitHub Pages provides HTTPS.

## Verification status

GitHub Actions checks JavaScript syntax and basic HTML structure/responsive markers. Database advisor checks are run after schema changes. These checks do not replace real end-to-end testing with separate customer and artisan accounts, testing on mobile devices, or a legal review of the privacy policy and terms before launch.

## Artisan approval safeguard

The production database applies `migrations/20261213_reapprove_artisan_profile_changes.sql`. When an artisan changes their public profession or city, the profile is automatically deactivated until an administrator reviews and re-approves it. Artisans cannot change their own activation status. This prevents an approved provider from silently changing the service/city shown to customers without review.

The production database also includes `migrations/20261213_allow_artisan_profile_photo_url_update.sql`, which grants only the `photo_url` column update needed by the artisan photo editor; ownership remains enforced by RLS and Storage policies.

## Request chat and offer safeguards

The production database applies `migrations/20261213_restrict_chat_to_active_requests_and_pending_offers.sql`. Artisan price offers can only be created with `pending` status; acceptance remains a customer-only database operation. Private chat reads and sends are restricted at the database level to the customer and assigned artisan while the request is `accepted` or `completed`, matching the frontend workflow.

## Service request update integrity

The production database applies `migrations/20261213_restrict_service_request_participant_updates.sql`. Customers can edit only their own unassigned new request details; the customer-only offer acceptance flow can update only the agreed-price fields. Artisans can claim eligible new requests and mark their accepted requests as completed, but cannot rewrite customer contact details, addresses, descriptions, or appointment data. Administrators retain moderation controls.


## Directory privacy and admin analytics (2026-12-13)

- Visitors who are not signed in can browse service categories only; artisan profiles are not returned to anonymous users.
- The artisan directory RPC is restricted to authenticated customer accounts. Artisan accounts and visitors cannot call it successfully.
- Registration creates the profile through the trusted Auth trigger; authenticated clients cannot insert their own profile row or assign a role.
- The `khidma_site_visits` table stores one anonymous visit identifier per browser tab session and the landing path. It does not store IP addresses or personal identifiers. Only the admin metrics RPC can read the total.
- `get_khidma_admin_accounts()` returns account email, name, phone, role, registration date and artisan niche/status only after checking admin authorization.
- `get_khidma_admin_metrics()` returns total visits, accounts, customer accounts, artisan accounts and service requests. Keep both admin RPCs restricted to authenticated users and admin-checked in the function body.


## Customer in-app messages and account administration (2026-12-13)

- The production database applies `migrations/20261213_customer_in_app_notifications_and_admin_controls.sql`.
- Every newly created customer profile receives an automatic KHIDMA welcome message in the in-app inbox.
- Customers can read only their own notifications; they can update only the read timestamp. Anonymous visitors cannot read the notification table.
- Administrators can send a private in-app message to an individual customer or artisan through the `admin_send_customer_message` RPC. The RPC checks administrator access in the database.
- Every new customer and artisan profile receives a role-specific welcome message in the in-app inbox. Artisans are told their profile must be reviewed before appearing in the directory.
- Only the main owner can delete a customer or artisan account through `delete_khidma_customer`. Customer deletion removes their service requests; artisan deletion removes their offers and sent messages while keeping customer request history and clearing the assigned artisan reference. The account deletion cannot be undone.
- The welcome trigger function has direct RPC execution revoked; it is intended to run only from the trusted profile-insert trigger.
- Customer inbox updates subscribe to Supabase Realtime. The `khidma_notifications` table is included in the `supabase_realtime` publication.


## Artisan request privacy (2026-12-13)

- Unassigned requests are returned to an active matching artisan through `get_matching_service_requests()`, which deliberately omits the customer's street address and phone number.
- Direct request-row reads are limited to the customer and the artisan assigned to that request. An artisan sees the full address only after accepting/being assigned to the request.
- The `service_requests.phone` column has no SELECT privilege for authenticated browser users. Customers retrieve their own phone through the owner-checked `get_my_service_request_phone` RPC. Do not grant direct SELECT on this column.
