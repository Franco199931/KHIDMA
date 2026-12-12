# KHIDMA — Supabase setup

KHIDMA uses Supabase Auth with **email + password** for customers and artisans. The browser uses only the project's publishable key; never expose a service-role secret.

## Database setup

1. In Supabase → SQL Editor, run `schema.sql` if you have not already created the application tables.
2. Then run `auth_setup.sql`. This installs a database trigger that creates the matching `profiles` row whenever a new Auth user is created. For artisan accounts it also creates an inactive `artisan_profiles` row.
3. Keep artisan profiles inactive until you have reviewed and approved them. The public listing policy exposes only active artisan profiles.

## Authentication settings

1. In Supabase → Authentication → Providers, make sure **Email** is enabled.
2. Choose whether to require email confirmation. If enabled, users must click the confirmation link before they can sign in.
3. In Authentication → URL Configuration, set the Site URL to your published KHIDMA site, for example `https://franco199931.github.io/KHIDMA/`, and add that exact URL to the allowed redirect URLs.
4. The KHIDMA frontend uses `supabase/config.js` for the project URL and publishable key. The publishable key is intended for browser use; never put a `service_role` or secret key in this file.

## Current implementation status

- Email/password customer and artisan signup forms are connected to Supabase Auth.
- Email/password sign-in and sign-out are connected.
- A database trigger creates each user's private profile row; artisan signup also creates a pending/inactive artisan profile.
- The existing demo service-request workflow and dashboard still use browser `localStorage`. They are **not yet connected** to `service_requests`.
- The displayed artisan cards are still demonstration data. Real artisan discovery, request creation, and order dashboards are a later integration step.

## Security notes

- Row Level Security remains enabled on application tables.
- The database trigger is responsible for creating profile rows; the browser does not receive elevated database credentials.
- Never expose a Supabase `service_role` secret in frontend code.
- Before production, add rate limiting/abuse protection, review account-role onboarding, and test with separate customer and artisan accounts.
