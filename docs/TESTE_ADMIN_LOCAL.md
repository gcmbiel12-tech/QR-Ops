# QR Ops — Procedimento de testes administrativos locais

Este procedimento é exclusivo para o Supabase LOCAL. Não execute os exemplos apontando para o projeto remoto.

## Pré-requisitos

1. Inicie a stack local com `npx supabase start`.
2. Confirme que a migration `20261213181618_create_user_entitlements.sql` aparece como aplicada em `npx supabase migration list --local`.
3. Abra o Supabase Studio local, exibido por `npx supabase status`.
4. Na área Authentication / Users, crie manualmente dois usuários de teste:
   - um usuário administrador;
   - um usuário comum, sem papel administrativo.
5. Copie os UUIDs exibidos pelo Studio. Não registre senhas, access tokens ou refresh tokens neste repositório.

## Configurar o primeiro administrador local

No SQL Editor do Studio LOCAL, substitua o UUID pelo usuário administrador criado acima e execute:

```sql
update auth.users
set raw_app_meta_data =
  coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'::jsonb
where id = 'UUID-DO-ADMIN';
```

Confirme que somente o usuário esperado recebeu o papel:

```sql
select id, raw_app_meta_data ->> 'role' as role
from auth.users
where id = 'UUID-DO-ADMIN';
```

O resultado deve apresentar `admin`. Essa alteração em `raw_app_meta_data` é uma operação administrativa no banco local. Nunca use `user_metadata` para conceder privilégios. Encerre a sessão do administrador no app/cliente de autenticação e entre novamente para obter um JWT atualizado.

## Iniciar a Edge Function

Em um terminal na raiz do projeto, mantenha a função servida localmente:

```powershell
npx supabase functions serve manage-entitlement
```

A função está configurada com `verify_jwt = true`. Use a URL local e a chave pública local exibidas por `npx supabase status`. O token Bearer deve ser o access token de uma sessão local válida. Não use service-role/secret key como token de usuário.

Exemplo PowerShell, mantendo os valores somente na sessão do terminal:

```powershell
$baseUrl = "http://127.0.0.1:58021"
$publicKey = "<CHAVE_PUBLICA_LOCAL>"
$adminAccessToken = "<ACCESS_TOKEN_DO_ADMIN_LOCAL>"
$targetUserId = "<UUID_DO_USUARIO_COMUM_LOCAL>"
$headers = @{
  apikey = $publicKey
  Authorization = "Bearer $adminAccessToken"
}
$endpoint = "$baseUrl/functions/v1/manage-entitlement"
```

## Casos de teste

### 1. Concessão (grant)

```powershell
$body = @{
  action = "grant"
  user_id = $targetUserId
  source = "manual"
} | ConvertTo-Json

Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType "application/json" -Body $body
```

Esperado: HTTP 200, `success = true`, `plan_code = professional` e `status = active`. Como `expires_at` foi omitido, a concessão manual não expira.

### 2. Renovação (renew)

Use uma data futura posterior a `starts_at` do registro:

```powershell
$body = @{
  action = "renew"
  user_id = $targetUserId
  expires_at = (Get-Date).ToUniversalTime().AddDays(30).ToString("o")
} | ConvertTo-Json

Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType "application/json" -Body $body
```

Esperado: HTTP 200, `status = active` e `expires_at` atualizado. Para testar `renew`, primeiro conceda um entitlement com expiração ou use o registro criado no caso anterior; a nova expiração deve ser posterior a `starts_at`.

### 3. Revogação (revoke)

```powershell
$body = @{
  action = "revoke"
  user_id = $targetUserId
} | ConvertTo-Json

Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType "application/json" -Body $body
```

Esperado: HTTP 200 e `status = revoked`. O registro deve permanecer na tabela.

### 4. Bloqueio de usuário comum

Repita uma chamada `grant` usando o access token do usuário comum, mantendo o mesmo endpoint e chave pública.

Esperado: HTTP 403 e código `forbidden`. O entitlement do usuário-alvo não deve ser alterado.

### 5. Sessão inválida e validações

- Sem Bearer token ou com token inválido: HTTP 401 (o gateway `verify_jwt` pode rejeitar antes de executar a função).
- Método diferente de POST/OPTIONS: HTTP 405 quando a requisição chegar à função.
- UUID inválido: HTTP 400, `invalid_user_id`.
- Ação desconhecida: HTTP 400, `invalid_action`.
- Renovação sem data futura válida: HTTP 400, `invalid_period`.
- Corpo JSON acima de 16 KiB: HTTP 413, `request_too_large`, quando a requisição passar pelo gateway e alcançar a função.

## Conferência no banco local

No SQL Editor do Studio LOCAL:

```sql
select user_id, plan_code, status, starts_at, expires_at, source
from public.user_entitlements
where user_id = 'UUID-DO-USUARIO-ALVO';
```

Verifique os estados após cada operação. Depois da revogação, o usuário-alvo deve voltar ao Free na próxima consulta de entitlement do aplicativo.

## Limpeza

Depois dos testes, remova os usuários de teste pela área Authentication / Users do Studio local, se não forem mais necessários. A FK `ON DELETE CASCADE` remove o entitlement associado. Não execute limpeza no projeto remoto.

## Limites deste procedimento

- Os testes ainda precisam ser executados manualmente no Supabase local; documentar o procedimento não equivale a validar os resultados.
- Não implante a Edge Function nem aplique migrations remotas nesta etapa.
- Não configure o primeiro administrador de produção por SQL manual ou por este procedimento. A estratégia de bootstrap de produção exige decisão e canal operacional próprios.
- Não inclua tokens, senhas, chaves ou arquivos de ambiente no Git.
