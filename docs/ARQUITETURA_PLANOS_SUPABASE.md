# QR Ops — Arquitetura de planos e entitlements no Supabase

Atualizado em: 13/12/2026

## Objetivo

Manter o plano Free como padrão e permitir que o Premium seja reconhecido somente por uma fonte de entitlement controlada no servidor. O aplicativo Flutter nunca poderá conceder, alterar ou renovar o próprio plano.

## Fonte oficial do plano

- Ausência de entitlement válido significa plano Free.
- A tabela `public.user_entitlements` é criada pela migration local `20261213181618_create_user_entitlements.sql`, com no máximo um registro atual por usuário (`user_id` como chave primária e FK para `auth.users`).
- O cliente autenticado poderá consultar somente o próprio registro.
- O cliente não terá permissões de INSERT, UPDATE ou DELETE nessa tabela.
- Somente processos confiáveis do backend poderão conceder, renovar, expirar ou revogar o Premium. A Edge Function local `manage-entitlement` implementa operações administrativas manuais; webhooks de pagamento ainda não foram implementados.
- Erro de rede, sessão inválida, resposta inesperada ou ausência de registro deve resultar em Free (fail closed).

## Estrutura planejada da tabela

| Coluna | Tipo | Finalidade |
|---|---|---|
| `user_id` | uuid, PK, FK auth.users ON DELETE CASCADE | Dono do entitlement |
| `plan_code` | text, CHECK | Por enquanto somente `professional` |
| `status` | text, CHECK | `active`, `pending`, `expired` ou `revoked` |
| `starts_at` | timestamptz | Início da concessão |
| `expires_at` | timestamptz nullable | Fim; NULL representa concessão sem expiração |
| `source` | text | Origem controlada: `manual`, `app_store`, `play_store` ou `stripe` |
| `provider_reference` | text nullable | Referência não secreta da transação/assinatura |
| `created_at` | timestamptz | Criação |
| `updated_at` | timestamptz | Última alteração feita pelo backend |

Um entitlement concede Premium somente quando `plan_code = professional`, `status = active`, `starts_at <= now()` e `expires_at IS NULL OR expires_at > now()`. Cancelamento de renovação não deve remover o acesso antes do fim do período pago; a regra final será implementada pelo backend quando o provedor de pagamento for escolhido.

Não armazenar tokens de compra, recibos brutos, chaves privadas ou segredos de provedores nesta tabela.

## Segurança e organização

1. Habilitar RLS na tabela.
2. Conceder SELECT somente a `authenticated`; não conceder acesso a `anon`.
3. Criar política SELECT com `(select auth.uid()) = user_id`.
4. Revogar INSERT, UPDATE e DELETE de `anon` e `authenticated`.
5. Não criar políticas de escrita para o cliente.
6. Não usar `user_metadata` ou valores vindos do cliente como autorização.
7. Não depender exclusivamente de `app_metadata`/JWT para refletir expiração ou revogação imediata; a leitura da fonte autoritativa deve validar o período. Qualquer cache futuro precisa ter prazo curto e estratégia de invalidação.
8. Ao trocar de usuário autenticado, o aplicativo volta imediatamente às capacidades Free enquanto carrega o entitlement da nova sessão; falhas e respostas atrasadas não mantêm permissões da conta anterior.
9. Revalidar o entitlement a cada cinco minutos e ao retornar ao primeiro plano. A atualização periódica mantém as permissões atuais durante a consulta; se a validação falhar, o serviço aplica Free. A revogação pode levar até cinco minutos para refletir enquanto o app permanece ativo, e é reconsultada imediatamente ao retomar o app.
10. Segredos e escrita privilegiada ficam exclusivamente em Edge Functions/backend. Nunca incluir service_role/secret key no Flutter ou no bundle Web.

## Ordem de migrations

O banco remoto QR Ops está na migration `20261207163458_revoke_public_execution_rls_auto_enable`. A migration local `202612120001_add_library_favorites_categories.sql` ainda não consta no histórico remoto.

Ordem obrigatória antes de ativar a sincronização de favoritos/categorias ou a nova estrutura de planos:

1. Revisar e aplicar, com autorização explícita, `202612120001_add_library_favorites_categories.sql`.
2. Verificar a estrutura remota e os advisors.
3. Criar migrations seguintes pelo comando oficial `supabase migration new` (CLI disponível via `npx supabase`).
4. Revisar SQL, RLS, grants e testes locais.
5. Aplicar a migration de entitlements somente após autorização explícita.
6. Validar leitura própria, isolamento entre usuários e impossibilidade de escrita pelo cliente.

Não aplicar migrations nem alterar dados/schema remotos durante a implementação local sem autorização específica.

## Operações administrativas locais

A função `supabase/functions/manage-entitlement/index.ts` exige JWT válido e valida o usuário com `auth.getUser()`. Somente usuários com `app_metadata.role = admin` podem executar operações. O papel deve ser atribuído por um canal confiável de administração Supabase; não é configurado pelo aplicativo nem por `user_metadata`.

- `grant`: cria ou substitui o entitlement como Premium ativo. `expires_at` pode ser `null` para concessão manual sem expiração; a origem padrão é `manual`.
- `renew`: exige entitlement existente e nova data `expires_at` futura; preserva `starts_at` e os metadados de origem/referência quando não forem enviados.
- `revoke`: altera o status para `revoked`; não exclui o registro.

Todas as operações usam a chave privilegiada somente no servidor. A função está configurada localmente com `verify_jwt = true`, mas ainda não foi implantada. Ela não processa webhooks nem valida recibos de lojas/pagamentos.

## Edge Function hardening

A função rejeita corpos JSON maiores que 16 KiB, exige timestamps ISO 8601 com fuso, valida UUIDs de usuários e limita referências do provedor a 200 caracteres. Oito testes Deno direcionados cobrem validações e leitura segura do corpo JSON. Os fluxos de autorização e alteração no banco ainda exigem testes de integração em uma instância local do Supabase; nenhum teste foi executado contra o projeto remoto. O procedimento manual está em `docs/TESTE_ADMIN_LOCAL.md`.

## Estado

- [x] Inspeção inicial do projeto Supabase, tabelas, RLS e histórico de migrations.
- [x] Definição da fonte autoritativa e do modelo de segurança.
- [x] Criar migration local de entitlements com Supabase CLI.
- [x] Implementar leitura de entitlement no Flutter com fallback seguro para Free.
- [x] Integrar capacidades dinâmicas na navegação, criação, recriação pela biblioteca e resumo da conta.
- [ ] Aplicar migrations pendentes no banco remoto somente após autorização explícita.
- [x] Criar Edge Function local `manage-entitlement` para concessão, renovação e revogação, exigindo JWT válido e `app_metadata.role = admin`; a chave privilegiada permanece somente no servidor.
- [ ] Configurar o papel administrativo por operação confiável e revisar os controles de acesso antes de qualquer deploy.
- [ ] Implementar integração com o provedor de pagamento e validação de eventos/assinaturas quando o provedor for escolhido.
- [ ] Testar Free, Premium válido, expirado, revogado, falha de rede e isolamento por usuário.

## Cobertura de testes local

- Testes unitários cobrem entitlement ativo, status/plano inválido, início futuro, expiração anterior e exata, datas malformadas e concessão sem expiração.
- Testes de widget cobrem troca de conta, descarte de resposta Premium atrasada da sessão anterior, retorno imediato ao Free durante a troca, logout, revalidação ao retomar o app e falha de consulta.
- A consulta real, RLS/isolamento entre usuários e falha de rede contra o projeto Supabase permanecem pendentes até a aplicação autorizada das migrations.

## Referências oficiais

- Supabase Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase Secure Data: https://supabase.com/docs/guides/database/secure-data
- Supabase Changelog: https://supabase.com/changelog?types=breaking-change
