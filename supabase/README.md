# KHIDMA — Supabase Phase 3 setup

This repository is currently a static GitHub Pages prototype. The existing demo still stores requests in the browser's localStorage. These files prepare the secure database layer; they do not claim a live Supabase connection.

## Included
- `schema.sql`: profiles, public artisan cards, service requests, indexes, and Row Level Security (RLS) policies.
- `config.example.js`: safe browser configuration template. It intentionally contains placeholders only.

## Activate Supabase
1. Create a project at https://supabase.com/.
2. Open **SQL Editor** in the Supabase dashboard.
3. Paste and run `schema.sql`.
4. Copy the Project URL and the publishable/anon key from Project Settings → API.
5. Put those values in your local config file based on `config.example.js`. Do not commit private keys.
6. Configure authentication (email/password or phone OTP), then implement the signup flow that creates a matching `profiles` row. The role must be selected and validated during onboarding.
7. Test with two separate accounts: a customer and an artisan. Verify that each can only see permitted requests.

## Security notes
- RLS is enabled on all application tables.
- Customer requests are scoped to the signed-in customer.
- Assigned artisans can read their own assigned requests and update status.
- Public visitors can discover only active artisan cards.
- Never expose a Supabase `service_role` secret in frontend code.
- Before production, add server-side validation, abuse protection, phone verification, and a reviewed account/role onboarding flow.

Until project credentials and authentication are configured, KHIDMA remains in demo/local mode.
