-- QR Ops — auditoria somente leitura para pre-publicacao
-- Execute no SQL Editor do projeto Supabase de producao.
-- Este arquivo NAO altera tabelas, politicas, funcoes ou dados.
-- Copie os resultados e compartilhe-os para compararmos com as migracoes do Git.

-- 1) Historico de migracoes aplicadas pelo Supabase CLI.
-- Se a tabela nao existir, informe isso; nao crie a tabela manualmente.
select version
from supabase_migrations.schema_migrations
order by version;

-- 2) Existencia das tabelas e estado de RLS.
select
  c.relname as table_name,
  c.relrowsecurity as rls_enabled,
  c.relforcerowsecurity as rls_forced
from pg_class c
where c.relnamespace = 'public'::regnamespace
  and c.relname in (
    'qr_records',
    'qr_sync_operations',
    'qr_record_tombstones'
  )
order by c.relname;

-- 3) Politicas RLS atualmente instaladas.
-- Para qr_records, esperamos quatro politicas owner-scoped:
-- SELECT, INSERT, UPDATE e DELETE, todas limitadas a auth.uid().
select
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'qr_records',
    'qr_sync_operations',
    'qr_record_tombstones'
  )
order by tablename, cmd, policyname;

-- 4) Privilégios efetivos e RPC de sincronizacao.
select
  'qr_records' as object_name,
  has_table_privilege('anon', 'public.qr_records', 'SELECT') as anon_select,
  has_table_privilege('anon', 'public.qr_records', 'INSERT') as anon_insert,
  has_table_privilege('authenticated', 'public.qr_records', 'SELECT') as authenticated_select,
  has_table_privilege('authenticated', 'public.qr_records', 'INSERT') as authenticated_insert,
  has_table_privilege('authenticated', 'public.qr_records', 'UPDATE') as authenticated_update,
  has_table_privilege('authenticated', 'public.qr_records', 'DELETE') as authenticated_delete
where to_regclass('public.qr_records') is not null;

select
  p.oid::regprocedure as function_name,
  p.prosecdef as security_definer,
  p.proconfig as function_settings,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute
from pg_proc p
where p.oid = to_regprocedure('public.apply_qr_sync_batch(jsonb)');

-- 5) Confirmar exclusao em cascata da conta para os registros QR.
select
  conname as constraint_name,
  confdeltype as delete_action_code,
  case confdeltype
    when 'c' then 'CASCADE'
    when 'r' then 'RESTRICT'
    when 'a' then 'NO ACTION'
    when 'n' then 'SET NULL'
    when 'd' then 'SET DEFAULT'
    else 'UNKNOWN'
  end as delete_action
from pg_constraint
where conrelid = to_regclass('public.qr_records')
  and contype = 'f'
  and conname = 'qr_records_author_id_fkey';
