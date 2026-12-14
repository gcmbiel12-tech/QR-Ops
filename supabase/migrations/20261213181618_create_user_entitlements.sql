-- Authoritative subscription entitlements. Client apps may read only their own row.
create table if not exists public.user_entitlements (
  user_id uuid primary key references auth.users (id) on delete cascade,
  plan_code text not null default 'professional'
    check (plan_code in ('professional')),
  status text not null default 'pending'
    check (status in ('active', 'pending', 'expired', 'revoked')),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  source text not null default 'manual'
    check (source in ('manual', 'app_store', 'play_store', 'stripe')),
  provider_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_entitlements_valid_period
    check (expires_at is null or expires_at > starts_at)
);

comment on table public.user_entitlements is
  'Server-managed subscription entitlements. Client roles have read-only access to their own row.';
comment on column public.user_entitlements.plan_code is
  'Authorized plan identifier. Missing or invalid entitlement always resolves to Free.';
comment on column public.user_entitlements.provider_reference is
  'Non-secret provider reference; never store purchase tokens or credentials here.';

alter table public.user_entitlements enable row level security;

revoke all on table public.user_entitlements from public, anon, authenticated;
grant select on table public.user_entitlements to authenticated;
grant all on table public.user_entitlements to service_role;

drop policy if exists "Users can read their own entitlement" on public.user_entitlements;
create policy "Users can read their own entitlement"
  on public.user_entitlements
  for select
  to authenticated
  using ((select auth.uid()) = user_id);
