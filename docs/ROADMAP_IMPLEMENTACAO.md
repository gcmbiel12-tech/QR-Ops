# QR Ops — Planejamento de implementação

Atualizado em: 13/12/2026

Este é o roteiro de execução vigente. A ordem define **o que será feito e quando**.
As etapas marcadas como concluídas representam funcionalidades já presentes no
código ou decisões já definidas; não significam que a auditoria final foi
realizada. A auditoria integrada fica para a última etapa.

## Legenda

- [x] Já implementado ou definido no projeto.
- [ ] Pendente de implementação.
- [~] Implementado parcialmente; falta complemento ou validação específica.

## Etapa 0 — Base já existente

| Estado | Entrega | Observação |
|---|---|---|
| [x] | Aplicativo Flutter com experiência Web/PWA e estrutura Android | Android ainda depende de build e teste em ambiente com SDK. |
| [x] | Leitura de QR Code e códigos de barras | Leitura normal já faz parte do app. |
| [x] | Leitura em massa sequencial | Fluxo com iniciar, pausar/retomar, finalizar e revisar resultados já foi desenvolvido. |
| [x] | Controle de duplicados na leitura em massa | Opção para permitir ou bloquear repetidos. |
| [x] | Leitura de imagem pela galeria | Fluxo individual e opção de adicionar imagem ao lote. |
| [x] | Importação/leitura de PDF na Web | Disponibilidade limitada à plataforma suportada. |
| [x] | Recursos do scanner: lanterna, troca de câmera e feedback de captura | Refinamentos ainda previstos na Etapa 1. |
| [x] | Criação e personalização de QR Codes | Preservar os fluxos existentes. |
| [x] | Exportação e compartilhamento de QR Codes | PNG/PDF conforme suporte atual. |
| [x] | Histórico e biblioteca de registros | Pesquisa, filtros, organização e ações já existentes. |
| [x] | Persistência local | SQLite nas plataformas nativas e IndexedDB na Web. |
| [x] | Autenticação e sincronização Supabase | Implementação existente; não alterar produção durante este roteiro. |

## Etapa 1 — Refinamento do scanner

**Quando:** primeira etapa de implementação, agora.

- [x] Adicionar controle de zoom à câmera, respeitando o intervalo suportado pelo dispositivo.
- [x] Melhorar a mira e os indicadores de enquadramento sem alterar a decodificação.
- [x] Refinar o feedback visual de código detectado, captura concluída, duplicata e erro.
- [x] Deixar estados de leitura, pausa e finalização mais claros.
- [x] Manter lanterna, troca de câmera, leitura normal e leitura em massa funcionando.
- [x] Acrescentar testes para os novos estados e controles.

**Implementação e limites:** o controle de zoom usa a escala normalizada de 0 a 1 disponibilizada pelo mobile_scanner, que adapta o ajuste à capacidade da câmera. É exibido apenas em Android/iOS; o plugin declara que o ajuste de zoom não é suportado na Web. A validação física do zoom, lanterna e troca de câmera permanece na Etapa 9.

**Critério de conclusão:** controles funcionais, interface clara e testes automatizados aprovados; teste físico de câmera será registrado na auditoria final.

## Etapa 2 — Organização do histórico e biblioteca

**Quando:** depois do scanner.

- [x] Implementar favoritos para QR Codes salvos.
- [x] Implementar categorias para organizar a biblioteca.
- [x] Permitir filtrar e localizar favoritos e categorias.
- [x] Preservar pesquisa, filtros, exclusão, exportação e sincronização atuais.
- [x] Persistir favoritos e categorias no SQLite e IndexedDB e incluí-los no contrato de sincronização por usuário.
- [x] Preparar migration Supabase para as novas colunas e atualizar a RPC transacional de sincronização.

**Implementação:** a biblioteca agora permite marcar/desmarcar favoritos, filtrar somente favoritos, atribuir categoria ao editar os detalhes e filtrar por categoria. Favoritos e categorias são preservados ao atualizar registros e trafegam na fila local de sincronização.

**Pendente de ativação remota:** a migration `supabase/migrations/202612120001_add_library_favorites_categories.sql` foi criada, mas não foi aplicada ao Supabase. A sincronização remota desses campos só estará ativa depois da aplicação autorizada dessa migration e do teste integrado. Nenhuma alteração remota foi executada.

**Critério de conclusão do código:** criar, editar, remover e filtrar favoritos/categorias sem perder registros nem misturar dados entre contas. A validação remota fica pendente da migration.

## Etapa 3 — Melhorias na criação de QR Codes

**Quando:** depois da organização do histórico.

- [x] Permitir duplicar um QR Code salvo para reutilizar seus dados (cópia com novo ID; conteúdo, tipo, nome, descrição e categoria preservados; original inalterado).
- [x] Permitir reutilizar configurações visuais já aplicadas (preferência local restaurada na próxima criação após salvar um QR Code).

- [x] Facilitar edição e recriação a partir de um item da biblioteca (conteúdo e metadados são pré-carregados; tipos estruturados sem editor reverso abrem como texto para preservar o payload original).
- [x] Melhorar a pré-visualização final sem remover opções existentes (ampliação em diálogo com zoom e pan, mantendo a prévia original e personalização).
- [x] Preservar criação individual, criação em massa, exportação e personalização já disponíveis (testes direcionados da criação e exportação passaram).

**Critério de conclusão:** duplicar e editar não altera o original; configurações reaproveitadas geram o mesmo resultado esperado.

## Etapa 4 — Gerenciamento de armazenamento

**Quando:** depois das melhorias de criação e antes de definir limites comerciais.

- [x] Exibir informações úteis sobre o armazenamento local e os dados sincronizados (contagem por tipo, estimativa textual, operações pendentes e última sincronização; sem confundir estimativa com tamanho físico do banco).
- [x] Definir limites técnicos seguros para histórico, biblioteca e arquivos (limites de arquivo validados antes de carregar bytes; consultas de biblioteca limitadas a 10.000 registros).
- [x] Permitir gerenciamento de dados pelo usuário, com confirmação antes de exclusões (limpeza do histórico, exclusão individual/em lote da biblioteca e exportação JSON já disponíveis).
- [x] Confirmar e documentar a retenção automática do histórico: leituras são excluídas após 7 dias; QR Codes salvos permanecem até exclusão manual.
- [x] Evitar armazenar imagens/arquivos desnecessários (imagens de leitura e OCR são processadas sem persistência; somente a logo personalizada é mantida localmente, limitada a 1 MB).
- [x] Tratar limites e falhas de armazenamento sem perda silenciosa de dados (pré-validação de tamanho de arquivo, erros de leitura/salvamento exibidos e exclusões informam falhas sem mascará-las).

**Limites técnicos já identificados (não são limites comerciais):**

- Histórico de leituras: retenção automática de 7 dias; QR Codes salvos não expiram automaticamente.
- Imagem para leitura de QR: até 20 MB, 40 megapixels e redimensionamento máximo de 2.600 px.
- Imagem para OCR: até 20 MB.
- PDF no Web: até 100 MB e 100 páginas para OCR e leitura de QR Codes.
- Logo personalizada: até 1 MB, armazenada localmente.
- Biblioteca: listagens limitadas aos 10.000 registros mais recentes por consulta; IndexedDB usa índice cronológico e cursor para não materializar toda a base; exportação JSON e importação de sincronização limitadas a 1.000 registros por operação.
- Conteúdo do QR: limite intrínseco da codificação QR com correção de erro alta; a biblioteca `qr` rejeita conteúdos que excedem a capacidade.

**Decisão definida:** manter a retenção automática de sete dias para leituras. QR Codes salvos não expiram automaticamente e só são removidos por ação do usuário. A biblioteca exibe até 10.000 registros por consulta; paginação adicional poderá ser adicionada se houver necessidade de consultar volumes maiores.

**Critério de conclusão:** limites documentados, gerenciamento compreensível e operações de exclusão seguras.

## Etapa 5 — Plano gratuito e limites de uso

**Quando:** depois de conhecer os custos e limites reais de armazenamento da Etapa 4.

- [x] Definir limites do plano gratuito por recurso e período.
- [x] Definir quais recursos serão ampliados no Premium.
- [x] Aplicar limites na lógica de negócio; não apenas esconder opções na interface.
- [x] Exibir o limite de criação em massa e as resoluções disponíveis no fluxo de criação.
- [x] Garantir que atingir um limite não apague dados existentes.
- [x] Manter o plano gratuito útil e funcional.

**Regras comerciais definidas e implementadas no modelo de capacidades:**

| Recurso | Gratuito | Premium |
|---|---|---|
| Criação individual de QR Codes | Ilimitada | Ilimitada |
| Criação em massa | Até 50 por operação | Até 500 por operação |
| Leitura QR e código de barras | Ilimitada | Ilimitada |
| Leitura em massa | Disponível | Disponível |
| Retenção de leituras | 7 dias | 7 dias |
| Biblioteca de QR Codes salvos | Sem limite comercial; limite técnico atual de consulta | Sem limite comercial; limite técnico atual de consulta |
| Modelos visuais | 3 modelos básicos | Todos os modelos |
| Paletas prontas | 3 paletas básicas | Todas as paletas |
| Cores personalizadas | Bloqueadas | Disponíveis |
| Molduras | 3 estilos básicos | Todos os estilos |
| Logo personalizada | Bloqueada | Disponível |
| Exportação PNG | Até 1024 × 1024 px | Até 2048 × 2048 px |
| Anúncios | Previstos | Sem anúncios |

**Regras complementares:**
- Não há cota mensal de criação. A criação individual e a leitura permanecem ilimitadas no plano gratuito.
- Não há limite comercial de histórico/biblioteca. A retenção de leituras segue a regra técnica de sete dias; QR Codes salvos não expiram.
- A criação em massa tem limite por operação: 50 itens no gratuito e 500 no Premium. O parser rejeita lotes acima do limite antes de salvar.
- As regras que envolvem geração e exportação são locais; não existe cota remota de criação a sincronizar com o Supabase nesta etapa. A identificação Premium foi implementada localmente na Etapa 6, mas depende das migrations remotas e da configuração administrativa antes de ser ativada em produção.
- A remoção de anúncios depende da implementação de publicidade da Etapa 7.

**Critério de conclusão:** regras documentadas, testadas e aplicadas de forma consistente nos fluxos locais. A identificação segura do assinante Premium permanece na Etapa 6.

## Etapa 6 — Estrutura de planos (Free primeiro, Premium depois)

**Quando:** depois da definição do plano gratuito.

**Ordem de execução:** concluir e validar a experiência Free antes de iniciar qualquer ativação Premium.

- [x] Exibir o plano gratuito e seus principais benefícios/limites na área da conta, inclusive sem autenticação.
- [x] Aplicar explicitamente as capacidades Free na criação principal e na recriação pela biblioteca; criação em massa herda as mesmas permissões.
- [x] Restringir também a exportação PDF à resolução máxima permitida pelo plano (1024 px no Free).
- [x] Validar o salvamento e a exibição do QR Code na biblioteca após a navegação entre áreas; ajustar o layout compacto para evitar overflow em telas menores.
- [x] Definir a arquitetura de entitlement autoritativo no Supabase, com plano Free por padrão, leitura somente do próprio registro e escrita exclusiva pelo backend. Documento: `docs/ARQUITETURA_PLANOS_SUPABASE.md`.
- [x] Criar migration local `20261213181618_create_user_entitlements.sql`, com RLS e leitura somente do próprio registro; sem aplicação remota.
- [x] Implementar consulta de entitlement no Flutter com validação de status/período e fallback seguro para Free.
- [x] Retornar imediatamente às capacidades Free durante a troca de conta, evitando reaproveitar temporariamente o entitlement da sessão anterior.
- [x] Revalidar o entitlement a cada cinco minutos e ao retornar o aplicativo ao primeiro plano; falhas de validação retornam ao plano Free.
- [x] Integrar as capacidades validadas à criação, recriação pela biblioteca, exportação PNG e resumo da conta.
- [ ] Validar a consulta contra o banco remoto após aplicar as migrations pendentes, com autorização.
- [x] Criar Edge Function local para concessão, renovação e revogação administrativa de entitlements, protegida por JWT e `app_metadata.role = admin`.
- [x] Reforcar a validacao de entrada da Edge Function: datas ISO 8601 com fuso, UUID, referencia do provedor e limite de 16 KiB para o corpo JSON.
- [x] Documentar o procedimento de configuração de administrador e os casos de teste exclusivamente no Supabase local (`docs/TESTE_ADMIN_LOCAL.md`).
- [ ] Configurar administradores por canal confiável e revisar a função antes de deploy.
- [ ] Executar testes de integracao de concessao, renovacao, revogacao e bloqueio de nao administradores somente no Supabase local; nunca executar contra producao.
- [ ] Integrar fluxo de pagamentos e notificações do provedor escolhido.
- [ ] Definir fluxo de assinatura e restauração de compras conforme plataforma de distribuição.
- [ ] Não integrar pagamentos reais antes de decisão e autorização específicas.
- [x] Testes unitários das regras de entitlement: plano/status, início futuro, expiração anterior e exata, datas inválidas e concessão sem expiração (`test/data/qr_plan_entitlement_service_test.dart`).
- [x] Testes de sessão: resposta atrasada de conta anterior ignorada, troca imediata para Free, logout, revalidação ao retomar o app e falha de consulta mantendo Free (`test/features/navigation/qr_ops_shell_entitlement_test.dart`).
- [ ] Testar consulta, isolamento RLS e falha real de rede contra Supabase após aplicar as migrations com autorização.

**Critério de conclusão:** permissões consistentes e sem possibilidade de liberar recursos Premium apenas por alteração local no cliente.

## Etapa 7 — Publicidade

**Quando:** depois de estabilizar as regras Free/Premium.

- [ ] Escolher provedor compatível com Web/PWA e Android.
- [ ] Definir locais e formatos não intrusivos.
- [ ] Não exibir anúncios durante a captura ou bloquear tarefas essenciais.
- [ ] Remover anúncios para usuários Premium, conforme regra definida.
- [ ] Implementar consentimento e configurações de privacidade aplicáveis.
- [ ] Medir impacto na experiência antes de ampliar a frequência.

**Critério de conclusão:** anúncios controlados, consentimento respeitado e experiência principal preservada.

## Etapa 8 — Privacidade, termos e preparação de distribuição

**Quando:** depois das funcionalidades e regras comerciais; antes de abrir a distribuição ao público.

- [ ] Finalizar Política de Privacidade com dados locais, sincronização, retenção e exclusão.
- [ ] Finalizar Termos de Uso e canal de contato.
- [ ] Disponibilizar os documentos dentro do aplicativo.
- [ ] Preparar ícones, imagens, capturas de tela e descrição comercial.
- [ ] Revisar instalação e atualização PWA.
- [ ] Preparar configuração e identidade Android para distribuição.
- [ ] Não publicar nem realizar deploy sem autorização explícita.

**Critério de conclusão:** documentos acessíveis, materiais de distribuição preparados e requisitos das plataformas documentados.

## Etapa 9 — Auditoria integrada e liberação

**Quando:** última etapa, após concluir as etapas anteriores.

- [ ] Revisar todas as alterações e o estado do Git.
- [ ] Executar análise estática e suíte completa de testes.
- [ ] Executar builds Web e Android quando o ambiente permitir.
- [ ] Testar câmera, zoom, lanterna, QR/barcode, leitura em massa e galeria em dispositivos reais.
- [ ] Testar histórico, favoritos, categorias, criação, exportação e armazenamento.
- [ ] Testar isolamento entre contas, sincronização, limites Free/Premium e publicidade.
- [ ] Verificar privacidade, permissões, mensagens de erro e acessibilidade.
- [ ] Corrigir regressões e atualizar a documentação.
- [ ] Preparar beta controlada; publicação ampla depende de autorização.

**Critério de conclusão:** funcionalidades críticas verificadas, sem regressões conhecidas e limitações de plataforma registradas.

## Regras de execução

1. Seguir a ordem das etapas; não iniciar uma etapa posterior enquanto a anterior
   não estiver implementada e com seus testes locais concluídos, salvo dependência
   identificada e documentada.
2. Analisar os arquivos envolvidos antes de alterar código.
3. Preservar funcionalidades existentes e alterações locais do projeto.
4. Entregar mudanças em etapas pequenas, com testes direcionados.
5. Não fazer commit, push, deploy, publicação, alteração remota do Supabase ou
   contratação de serviços sem autorização explícita.
6. A auditoria completa permanece reservada à Etapa 9; testes direcionados durante
   cada implementação continuam obrigatórios.
7. Atualizar este documento ao concluir cada etapa, marcando [x] somente o que
   estiver realmente implementado e validado no escopo daquela etapa.
