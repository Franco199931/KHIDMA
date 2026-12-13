-- Allow an artisan to save the public URL of their own uploaded profile photo.
-- RLS and the artisan profile update trigger continue to restrict ownership and approval state.
grant update (photo_url) on public.artisan_profiles to authenticated;
