-- Keep the RLS event-trigger helper internal; it must not be callable through PostgREST.
-- The database event trigger continues to invoke the trigger function internally.
revoke all on function public.rls_auto_enable() from public, anon, authenticated;
