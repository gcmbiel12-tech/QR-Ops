-- Keep the RLS event-trigger helper internal; it must not be callable through PostgREST.
-- The database event trigger continues to invoke the trigger function internally.
DO $migration$
BEGIN
  IF to_regprocedure('public.rls_auto_enable()') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;
  END IF;
END;
$migration$;
