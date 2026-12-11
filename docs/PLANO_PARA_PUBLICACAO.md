# Plano para publicaÃ§Ã£o â€” QR Ops

**Auditoria realizada em:** 12/11/2026
**RepositÃ³rio:** `gcmbiel12-tech/QR-Ops`
**Branch auditada:** `main`
**Commit publicado auditado:** `0b4db3a` â€” Improve OCR text formatting and confidence review
**Objetivo:** consolidar o estado real do produto, os riscos, as pendÃªncias e a sequÃªncia mÃ­nima para iniciar a publicaÃ§Ã£o pÃºblica.

---

## 1. Parecer executivo

O QR Ops jÃ¡ possui uma base funcional relevante e o fluxo tÃ©cnico de publicaÃ§Ã£o Web estÃ¡ operando: o GitHub Actions concluiu com sucesso a anÃ¡lise configurada, os testes, a compilaÃ§Ã£o Vercel e o deploy de produÃ§Ã£o do commit `0b4db3a`. O endereÃ§o pÃºblico `https://qrops-six.vercel.app/` respondeu HTTP 200 e entregou a pÃ¡gina com tÃ­tulo QR Ops e bootstrap do Flutter.

**ConclusÃ£o:** a infraestrutura de publicaÃ§Ã£o Web estÃ¡ funcionando. O projeto, porÃ©m, ainda nÃ£o deve ser considerado pronto para divulgaÃ§Ã£o pÃºblica ampla. Existem validaÃ§Ãµes operacionais e de seguranÃ§a que nÃ£o foram comprovadas em ambiente real, alÃ©m de pendÃªncias de produto e documentaÃ§Ã£o.

A recomendaÃ§Ã£o Ã© fazer uma **liberaÃ§Ã£o controlada (beta)** depois de fechar os bloqueios listados neste documento. NÃ£o recomendo adicionar funcionalidades grandes antes disso.

### SituaÃ§Ã£o resumida

| Ãrea | SituaÃ§Ã£o auditada | Parecer |
|---|---|---|
| GitHub â†’ GitHub Actions â†’ Vercel | Workflow do commit auditado concluÃ­do com sucesso | Aprovado |
| Site pÃºblico | HTTP 200; tÃ­tulo e bootstrap presentes | Smoke test aprovado |
| Testes Flutter locais | 136 passaram; 2 ignorados | Aprovado com ressalvas |
| AnÃ¡lise estÃ¡tica local | 0 erros reportados; 20 itens informativos; comando padrÃ£o retornou cÃ³digo 1 | Melhorar |
| Build Web local | `flutter build web --release` concluído com código 0 | Aprovado, com avisos não bloqueantes
| Login e Google OAuth | CÃ³digo implementado; fluxo real de produÃ§Ã£o nÃ£o foi revalidado nesta auditoria | Pendente de teste real |
| SincronizaÃ§Ã£o Supabase | ImplementaÃ§Ã£o, fila, RPC e migraÃ§Ãµes presentes | Pendente de validar no Supabase remoto |
| RLS e isolamento de usuÃ¡rios | MigraÃ§Ãµes e testes SQL existem | Pendente de executar/confirmar no banco remoto |
| ExclusÃ£o de conta | UI e Edge Function implementadas | Pendente de teste real em produÃ§Ã£o |
| Central de Feedback | NÃ£o localizada no produto | Pendente de implementaÃ§Ã£o |
| Termos e Privacidade | NÃ£o localizados como pÃ¡ginas/documentos finais do produto | Pendente |
| Testes fÃ­sicos de cÃ¢mera e arquivos | NÃ£o comprovados nesta auditoria | Pendente |
| DocumentaÃ§Ã£o tÃ©cnica | HÃ¡ documentos antigos com informaÃ§Ãµes contraditÃ³rias | Atualizar |

---

## 2. O que jÃ¡ estÃ¡ implementado

### 2.1 CriaÃ§Ã£o de QR Codes
- CriaÃ§Ã£o de QR Codes com diferentes tipos de conteÃºdo.
- PrÃ©-visualizaÃ§Ã£o antes de salvar.
- PersonalizaÃ§Ã£o visual.
- CriaÃ§Ã£o em lote.
- ExportaÃ§Ã£o PNG e PDF.
- HistÃ³rico e organizaÃ§Ã£o dos registros.

### 2.2 Leitura e escaneamento
- Leitura por cÃ¢mera com a biblioteca de scanner.
- Leitura de arquivos de imagem.
- Leitura de QR Codes em PDF na Web.
- Fluxo de leitura em lote.
- OCR de imagens e documentos PDF.
- PrÃ©-processamento de imagem, mÃºltiplas tentativas de OCR e organizaÃ§Ã£o do texto reconhecido.
- SinalizaÃ§Ã£o de trechos de baixa confianÃ§a para revisÃ£o.

### 2.3 Conta e dados
- Cadastro e login por e-mail/senha.
- Login com Google.
- RecuperaÃ§Ã£o de senha.
- EdiÃ§Ã£o do nome da conta.
- ExportaÃ§Ã£o de dados locais em JSON.
- AtivaÃ§Ã£o, pausa, retomada e desativaÃ§Ã£o da sincronizaÃ§Ã£o.
- ImportaÃ§Ã£o de registros locais mediante consentimento.
- ExclusÃ£o de conta e dados, com confirmaÃ§Ã£o e exigÃªncia de autenticaÃ§Ã£o recente.
- PersistÃªncia local em IndexedDB na Web e SQLite nas plataformas nativas.

### 2.4 Infraestrutura
- Supabase Auth, PostgreSQL, repositÃ³rios e sincronizaÃ§Ã£o implementados no cÃ³digo.
- MigraÃ§Ãµes SQL para histÃ³rico, metadados, revisÃµes, sincronizaÃ§Ã£o transacional, idempotÃªncia e exclusÃ£o em cascata.
- Workflow GitHub Actions para analisar, testar, compilar e publicar no Vercel.
- ConfiguraÃ§Ã£o Web usando credencial pÃºblica do Supabase. A chave privilegiada nÃ£o deve ser incluÃ­da no cliente.

---

## 3. Problemas e riscos encontrados

### P0 â€” Bloqueios para divulgaÃ§Ã£o pÃºblica ampla

#### 3.1 Validar o estado real das migraÃ§Ãµes no Supabase
**ConstataÃ§Ã£o:** existem migraÃ§Ãµes no repositÃ³rio, mas o Supabase CLI nÃ£o estÃ¡ disponÃ­vel no PATH do computador auditado. Portanto, nÃ£o foi possÃ­vel consultar o histÃ³rico de migraÃ§Ãµes aplicadas no projeto remoto.

**Risco:** o cÃ³digo pode depender de tabelas, colunas, polÃ­ticas ou funÃ§Ãµes RPC que ainda nÃ£o estejam aplicadas no banco de produÃ§Ã£o.

**AÃ§Ã£o necessÃ¡ria:**
- Conferir no Supabase se todas as migraÃ§Ãµes atÃ© `202611100001_cascade_qr_records_on_user_delete.sql` foram aplicadas.
- Conferir a existÃªncia da funÃ§Ã£o `apply_qr_sync_batch`, das tabelas de operaÃ§Ãµes/tombstones e dos campos de revisÃ£o.
- NÃ£o executar migraÃ§Ãµes novamente Ã s cegas; comparar primeiro o histÃ³rico remoto com os arquivos versionados.

#### 3.2 Comprovar isolamento de dados (RLS) com duas contas reais
**ConstataÃ§Ã£o:** hÃ¡ polÃ­ticas e testes SQL para isolamento por proprietÃ¡rio. O cÃ³digo atual de preparaÃ§Ã£o de seguranÃ§a restringe os registros ao prÃ³prio usuÃ¡rio; isso precisa ser confirmado no banco remoto.

**Risco:** exposiÃ§Ã£o de dados de uma conta para outra caso alguma polÃ­tica antiga ou criada pelo Dashboard permaneÃ§a permissiva.

**AÃ§Ã£o necessÃ¡ria:**
- Testar conta A e conta B.
- Confirmar que A nÃ£o consulta, altera ou exclui registros de B.
- Confirmar que usuÃ¡rio anÃ´nimo nÃ£o consulta nem grava dados.
- Confirmar que a autoria nÃ£o pode ser falsificada pelo cliente.
- Revisar tambÃ©m as polÃ­ticas das tabelas de sincronizaÃ§Ã£o e tombstones.

#### 3.3 Testar autenticaÃ§Ã£o e e-mails em produÃ§Ã£o
**ConstataÃ§Ã£o:** os fluxos estÃ£o implementados no cÃ³digo, mas nÃ£o foram reexecutados com contas reais durante esta auditoria.

**AÃ§Ã£o necessÃ¡ria:**
- Criar uma conta de teste por e-mail.
- Testar login e logout.
- Testar login Google e retorno ao domÃ­nio publicado.
- Testar recuperaÃ§Ã£o de senha e recebimento do e-mail.
- Conferir SMTP, remetente, limites e URLs de redirecionamento do Supabase.
- Confirmar o comportamento de confirmaÃ§Ã£o de e-mail conforme a configuraÃ§Ã£o escolhida.

#### 3.4 Testar exclusÃ£o de conta de ponta a ponta
**ConstataÃ§Ã£o:** hÃ¡ uma Edge Function `delete-account`, protegida por JWT, que exige autenticaÃ§Ã£o recente (atÃ© cinco minutos) e utiliza credencial privilegiada apenas no servidor. O fluxo depende de a funÃ§Ã£o estar publicada e de suas variÃ¡veis de servidor estarem configuradas.

**AÃ§Ã£o necessÃ¡ria:**
- Confirmar que a Edge Function estÃ¡ implantada no Supabase.
- Conferir as variÃ¡veis de ambiente necessÃ¡rias no ambiente remoto, sem expor valores.
- Testar exclusÃ£o de uma conta descartÃ¡vel.
- Confirmar remoÃ§Ã£o da conta e dos registros associados.
- Confirmar limpeza local e comportamento quando a rede falhar.
- NÃ£o testar com a conta principal.

#### 3.5 Publicar polÃ­tica de privacidade e termos de uso
**ConstataÃ§Ã£o:** nÃ£o foram localizadas pÃ¡ginas finais de PolÃ­tica de Privacidade e Termos de Uso integradas ao produto.

**AÃ§Ã£o necessÃ¡ria:**
- Explicar quais dados sÃ£o armazenados localmente e quais podem ser sincronizados com o Supabase.
- Explicar autenticaÃ§Ã£o, retenÃ§Ã£o, exclusÃ£o de conta, exportaÃ§Ã£o e tratamento de feedback.
- Definir canal de contato do responsÃ¡vel pelo produto.
- Disponibilizar os documentos antes de abrir cadastro ao pÃºblico.

---

### P1 â€” NecessÃ¡rio para uma beta bem acompanhada

#### 3.6 Central de Feedback
**ConstataÃ§Ã£o:** nÃ£o foi localizada funcionalidade para enviar sugestÃµes, reclamaÃ§Ãµes e bugs.

**ImplementaÃ§Ã£o proposta:**
- Categorias: SugestÃ£o, ReclamaÃ§Ã£o e Reportar bug.
- TÃ­tulo e descriÃ§Ã£o obrigatÃ³rios.
- Anexo opcional de imagem.
- IdentificaÃ§Ã£o automÃ¡tica do usuÃ¡rio, data, versÃ£o e Ã¡rea do aplicativo.
- Consulta do prÃ³prio usuÃ¡rio aos seus envios e respectivos estados.
- Painel administrativo restrito para triagem, resposta e alteraÃ§Ã£o de status.
- RLS para impedir que um usuÃ¡rio veja feedback de outro.

A central deve ser implementada antes da beta pÃºblica, pois serÃ¡ o canal de suporte e coleta de problemas.

#### 3.7 Testes reais dos fluxos de cÃ¢mera, imagem e PDF
**ConstataÃ§Ã£o:** os testes automatizados cobrem regras e componentes, mas nÃ£o substituem a validaÃ§Ã£o em aparelhos e navegadores reais.

**AÃ§Ã£o necessÃ¡ria:**
- CÃ¢mera em Android e navegador mÃ³vel.
- PermissÃ£o negada, permissÃ£o concedida e tentativa de reabrir cÃ¢mera.
- Dois QR Codes prÃ³ximos e leitura em lote.
- Imagem nÃ­tida, inclinada, desfocada e com baixa iluminaÃ§Ã£o.
- PDF com um QR, vÃ¡rios QR, QR pequeno e pÃ¡ginas digitalizadas.
- PDF grande e arquivo invÃ¡lido.
- OCR de texto corrido, listas, tÃ­tulos, tabelas e imagens com sombras.
- Confirmar que a leitura e o OCR nÃ£o alteram silenciosamente o conteÃºdo original.

#### 3.8 Validar sincronizaÃ§Ã£o e troca de conta
**AÃ§Ã£o necessÃ¡ria:**
- Ativar sincronizaÃ§Ã£o com consentimento.
- Importar dados locais e confirmar a quantidade importada.
- Desconectar a internet durante uma operaÃ§Ã£o.
- Reconectar e confirmar que a fila Ã© processada sem duplicar registros.
- Editar/excluir em um dispositivo e sincronizar no outro.
- Alternar entre duas contas no mesmo navegador/dispositivo.
- Confirmar que dados locais pendentes nÃ£o migram para a conta errada.
- Confirmar estados de conflito e operaÃ§Ãµes pendentes.

#### 3.9 Tratar falhas de inicializaÃ§Ã£o do Supabase com transparÃªncia
**ConstataÃ§Ã£o:** o bootstrap captura falhas de configuraÃ§Ã£o/inicializaÃ§Ã£o do Supabase e mantÃ©m o modo local disponÃ­vel. Isso protege a abertura do app, mas pode deixar a autenticaÃ§Ã£o indisponÃ­vel sem explicar claramente a causa ao usuÃ¡rio.

**Melhoria:** apresentar estado claro de serviÃ§o indisponÃ­vel/configuraÃ§Ã£o incompleta na Ã¡rea da conta, sem exibir detalhes tÃ©cnicos ou segredos. Preservar o modo local quando o serviÃ§o remoto falhar.

---

### P2 â€” Melhorias recomendadas, sem bloquear a primeira beta

- Atualizar Ã­cones, favicon e identidade visual do PWA; ainda hÃ¡ elementos herdados do scaffold Flutter.
- Revisar textos de ajuda e mensagens de erro para reduzir dÃºvidas.
- Revisar acessibilidade: contraste, foco, semÃ¢ntica, navegaÃ§Ã£o por teclado e leitores de tela.
- Definir limites de tamanho e mensagens para arquivos grandes.
- Criar uma rotina simples de acompanhamento de erros e disponibilidade.
- Atualizar README, ARCHITECTURE e PROJECT_STATUS para refletir o produto atual.
- Definir uma versÃ£o de lanÃ§amento e um procedimento simples de rollback.
- Avaliar instalaÃ§Ã£o PWA e comportamento offline em navegadores mÃ³veis.
- Deixar planos pagos, pagamentos, IA e analista de dados para depois da estabilizaÃ§Ã£o.

---

## 4. Resultado dos testes executados

### 4.1 Testes automatizados locais
Comando: `flutter test --reporter expanded`

**Resultado:** 137 testes passaram e 2 foram ignorados.

Um dos testes ignorados Ã© a integraÃ§Ã£o com Supabase local, que exige as variÃ¡veis `QR_OPS_LOCAL_SUPABASE_URL` e `QR_OPS_LOCAL_SUPABASE_KEY`. Portanto, a integraÃ§Ã£o real com Supabase nÃ£o foi comprovada pela suÃ­te local nesta execuÃ§Ã£o.

A execuÃ§Ã£o tambÃ©m incluiu um teste auxiliar local de auditoria de exportaÃ§Ã£o PDF/PNG que estÃ¡ sem rastreamento no Git. Esse arquivo nÃ£o faz parte do commit publicado.

### 4.2 AnÃ¡lise estÃ¡tica local
Comando: `flutter analyze`

**Resultado:** 20 itens informativos e nenhum erro de compilaÃ§Ã£o reportado pelo analisador. O comando padrÃ£o terminou com cÃ³digo 1 porque trata esses itens informativos como resultado nÃ£o limpo.

Os itens sÃ£o principalmente recomendaÃ§Ãµes de estilo (blocos em condicionais, interpolaÃ§Ã£o de strings) e avisos de `print` no teste auxiliar local. O workflow oficial utiliza `--no-fatal-infos` e concluiu com sucesso.

**Melhoria recomendada:** reduzir esses itens e fazer o comando padrÃ£o `flutter analyze` terminar com cÃ³digo 0, sem mascarar avisos reais.

### 4.3 CI e deploy
Foi consultado o workflow do GitHub Actions associado ao commit `0b4db3a`.

**Resultado:** execuÃ§Ã£o concluÃ­da com sucesso. As etapas de instalaÃ§Ã£o de dependÃªncias, anÃ¡lise, testes Flutter, configuraÃ§Ã£o Vercel, build Vercel, verificaÃ§Ã£o do artefato e deploy de produÃ§Ã£o terminaram com sucesso.

### 4.4 Smoke test do endereÃ§o pÃºblico
Foi feita uma requisiÃ§Ã£o HTTP para `https://qrops-six.vercel.app/`.

**Resultado:** HTTP 200; tÃ­tulo da pÃ¡gina `QR Ops`; arquivo de bootstrap Flutter presente na resposta.

Isso confirma que o endereÃ§o estÃ¡ respondendo, mas nÃ£o comprova todos os fluxos internos do aplicativo.

### 4.5 Build Web local
Comando: `flutter build web --release`

**Resultado:** compilação concluída com código 0 em aproximadamente 78 segundos. O Flutter informou que o teste preliminar de WASM foi bem-sucedido e emitiu um aviso de fonte CupertinoIcons ausente no conjunto de fontes encontrado. O build não foi bloqueado. O aviso de CupertinoIcons deve ser revisado para confirmar se há referência visual que possa ficar sem ícone.

### 4.6 Limitações desta auditoria
NÃ£o foram comprovados nesta execuÃ§Ã£o:
- Fluxo completo de interface no navegador com automaÃ§Ã£o E2E real.
- Login Google e recuperaÃ§Ã£o de senha com contas reais.
- SincronizaÃ§Ã£o entre dois usuÃ¡rios/dispositivos contra o Supabase remoto.
- Teste das polÃ­ticas RLS no banco de produÃ§Ã£o.
- ExclusÃ£o real de uma conta descartÃ¡vel.
- CÃ¢mera fÃ­sica em Android/iOS.
- Leitura de arquivos reais em diferentes aparelhos.
- MigraÃ§Ãµes efetivamente aplicadas no Supabase remoto.

---

## 5. Estado do Git e arquivos locais

No momento da auditoria, a branch local `main` estava sincronizada com `origin/main` no commit `0b4db3a`, mas havia alteraÃ§Ãµes locais nÃ£o publicadas:

- Modificados: `lib/features/qr_scan/qr_scan_page.dart` e `test/features/qr_scan/qr_scan_page_test.dart`.
- NÃ£o rastreados: `_qr_ops_ocr_audit.cjs`, `_qr_ops_pdf_audit.cjs`, `_qr_ops_pdf_page.png`, `_qr_ops_png_audit.cjs` e `test/_audit_pdf_emit_test.dart`.

A alteraÃ§Ã£o em `qr_scan_page.dart` reÃºne a seleÃ§Ã£o/arraste de imagem ou PDF em uma Ã¡rea de upload e ajusta o processamento dos arquivos. Ela nÃ£o estÃ¡ no commit auditado nem no deploy identificado pelo workflow.

**Importante:** esses arquivos foram preservados. NÃ£o foram descartados, adicionados ao Git, commitados ou enviados nesta auditoria. Antes de publicar essa melhoria, revisar o diff completo, adicionar testes especÃ­ficos e sÃ³ entÃ£o preparar o commit.

---

## 6. SequÃªncia de trabalho atÃ© a publicaÃ§Ã£o

A sequÃªncia abaixo prioriza os bloqueios reais e evita abrir frentes desnecessÃ¡rias.

| Ordem | Bloco | Entrega | CritÃ©rio para concluir |
|---:|---|---|---|
| 1 | Revisar alteraÃ§Ãµes locais | Validar upload de imagem/PDF em `qr_scan_page.dart` | Diff revisado, testes adicionados e regressÃµes descartadas |
| 2 | Supabase remoto | Conferir migraÃ§Ãµes, funÃ§Ãµes, variÃ¡veis e RLS | Banco remoto compatÃ­vel com o cÃ³digo e isolamento comprovado |
| 3 | AutenticaÃ§Ã£o | Validar e-mail, Google, recuperaÃ§Ã£o e logout | Fluxos reais concluÃ­dos no domÃ­nio publicado |
| 4 | ExclusÃ£o de conta | Validar Edge Function e limpeza de dados | Conta descartÃ¡vel e dados removidos corretamente |
| 5 | Central de Feedback | FormulÃ¡rio, armazenamento, acompanhamento e administraÃ§Ã£o | UsuÃ¡rios veem apenas os prÃ³prios relatos; administrador autorizado gerencia |
| 6 | Documentos legais | Termos de Uso e PolÃ­tica de Privacidade | Documentos acessÃ­veis no app e revisados |
| 7 | E2E fÃ­sico e funcional | CÃ¢mera, QR prÃ³ximos, arquivos, PDF, OCR e sincronizaÃ§Ã£o | CenÃ¡rios crÃ­ticos aprovados em dispositivos reais |
| 8 | RevisÃ£o final | AnÃ¡lise, testes, build, Git e CI | Sem falhas crÃ­ticas; CI e deploy aprovados |
| 9 | Beta controlada | Liberar para grupo pequeno | Feedback recebido e problemas crÃ­ticos tratados |
| 10 | PublicaÃ§Ã£o ampla | Divulgar o QR Ops | CritÃ©rios de lanÃ§amento atendidos |

---

## 7. Checklist de liberaÃ§Ã£o

### Bloqueadores
- [ ] MigraÃ§Ãµes remotas conferidas.
- [ ] RLS validada com duas contas.
- [ ] Cadastro/login por e-mail testados.
- [ ] Google OAuth testado no domÃ­nio final.
- [ ] RecuperaÃ§Ã£o de senha e SMTP testados.
- [ ] Edge Function de exclusÃ£o publicada e testada.
- [ ] PolÃ­tica de Privacidade publicada.
- [ ] Termos de Uso publicados.

### Antes da beta
- [x] Revisao do codigo de upload e testes automatizados concluida.
- [ ] Teste manual de selecao e arraste de imagem/PDF em navegador e dispositivos.
- [ ] Central de Feedback implementada.
- [ ] Fluxos de cÃ¢mera e PDF testados em dispositivos reais.
- [ ] SincronizaÃ§Ã£o offline/online e troca de conta testadas.
- [ ] Mensagens de erro e estados de serviÃ§o revisados.
- [ ] DocumentaÃ§Ã£o tÃ©cnica atualizada.

### Antes da divulgaÃ§Ã£o ampla
- [ ] CI aprovado no commit candidato.
- [ ] Deploy de produÃ§Ã£o concluÃ­do.
- [ ] Smoke test no endereÃ§o final.
- [ ] Teste em computador e celular.
- [ ] Procedimento de rollback conhecido.
- [ ] Canal de suporte e acompanhamento de feedback funcionando.

---

## 8. DecisÃ£o recomendada

**NÃ£o Ã© necessÃ¡rio reconstruir o QR Ops nem mudar sua arquitetura para publicar a primeira versÃ£o Web.** A base atual jÃ¡ Ã© suficiente para avanÃ§ar para uma beta, desde que os bloqueadores de seguranÃ§a, autenticaÃ§Ã£o e operaÃ§Ã£o sejam comprovados.

O prÃ³ximo trabalho deve comeÃ§ar pelo **Bloco 1 â€” revisar a alteraÃ§Ã£o local de upload** e seguir para o **Bloco 2 â€” validar o Supabase remoto**. Depois, implementar Feedback e documentos legais, concluir os testes fÃ­sicos e liberar uma beta controlada.

NÃ£o recomendo, neste momento, iniciar pagamentos, planos, IA, aplicativo Android de loja ou o analista de dados. Esses itens aumentariam o escopo sem resolver os riscos atuais da publicaÃ§Ã£o.

**Status final da auditoria: PUBLICAÃ‡ÃƒO WEB TÃ‰CNICA FUNCIONANDO; PRONTO PARA FASE FINAL DE PREPARAÃ‡ÃƒO, MAS AINDA NÃƒO LIBERADO PARA DIVULGAÃ‡ÃƒO PÃšBLICA AMPLA.**





---

## 9. Atualização da auditoria — 15/11/2026 (Bloco 1)

### Revisão da alteração local de upload

Foi revisado o diff completo de `lib/features/qr_scan/qr_scan_page.dart`. A alteração consolida a seleção de arquivos em uma área de upload, mantém o suporte de arrastar e soltar nas plataformas compatíveis e encaminha imagens e PDFs ao processamento existente.

**Problema identificado e corrigido:** a nova área anunciava suporte a imagem e PDF em todas as plataformas, mas a leitura de PDF está implementada somente na Web. Em Android, iOS e desktop nativo, selecionar um PDF resultaria em uma mensagem de erro. A seleção e o arraste agora oferecem PDF somente na Web; nas outras plataformas, a interface informa que o envio é de imagem. O fluxo de imagem foi preservado.

### Arquivos modificados nesta etapa
- `lib/features/qr_scan/qr_scan_page.dart` — ajuste da disponibilidade de PDF por plataforma e texto da área de upload.
- `test/features/qr_scan/qr_scan_page_test.dart` — novo teste para garantir que plataformas sem leitura de PDF exibam somente a opção de imagem.

### Validação após a correção
- Testes da tela de leitura: **9 aprovados**.
- Suíte Flutter completa: **137 aprovados, 2 ignorados**.
- `dart analyze` nos dois arquivos alterados: **sem problemas**.
- `flutter build web --release`: **aprovado**, código de saída 0.
- `git diff --check`: **aprovado**.

O build Web continua emitindo o aviso já observado sobre a fonte CupertinoIcons; não bloqueou a compilação.

### O que ainda falta validar manualmente
- Selecionar uma imagem pelo botão no navegador e confirmar a leitura.
- Arrastar uma imagem para a área de upload e confirmar a leitura.
- Selecionar um PDF no navegador e confirmar a extração dos QR Codes.
- Testar seleção de imagem em Android/iOS.
- Confirmar visualmente o layout em tela pequena e desktop.

Esses testes exigem arquivos reais e dispositivos/navegador. A aprovação automatizada não substitui essa validação.

**Estado do Bloco 1:** revisão do código e validação automatizada concluídas; validação manual de arquivos permanece pendente. Nenhum commit ou push foi realizado. O deploy público continua no commit anterior até que haja autorização para publicar as alterações.



---

## 10. Atualização da auditoria — 15/11/2026 (Bloco 2: Supabase)

### Revisão local concluída

Foram encontradas oito migrações versionadas no repositório:

1. `202610220001_create_shared_qr_records.sql`
2. `202610230001_restrict_qr_record_history_to_owner.sql`
3. `202610230002_add_qr_record_metadata.sql`
4. `202610230003_add_remote_record_revision.sql`
5. `202610240001_add_transactional_qr_sync.sql`
6. `202610240002_harden_sync_idempotency.sql`
7. `202611100001_cascade_qr_records_on_user_delete.sql`
8. `20261207163458_revoke_public_execution_rls_auto_enable.sql`

A leitura do código confirma que a aplicação depende da tabela `qr_records`, das tabelas `qr_sync_operations` e `qr_record_tombstones`, da RPC `apply_qr_sync_batch(jsonb)` e da chave estrangeira de exclusão em cascata.

### Risco importante identificado na sequência

A primeira migração cria uma política de leitura compartilhada para usuários autenticados. A migração seguinte remove todas as políticas existentes e cria quatro políticas limitadas ao proprietário do registro.

**Consequência:** se a migração `202610230001_restrict_qr_record_history_to_owner.sql` não tiver sido aplicada no Supabase remoto, a política de leitura compartilhada da migração inicial poderá continuar permitindo que usuários autenticados consultem registros de outras contas. Isso precisa ser confirmado antes de liberar o produto.

Também é necessário confirmar:
- Migrações `202610240001` e `202610240002`: necessárias para o protocolo de sincronização utilizado pelo app.
- Migração `202611100001`: altera a FK de `qr_records.author_id` para `ON DELETE CASCADE`, necessária para a exclusão de conta não ficar bloqueada por registros relacionados.
- RLS habilitada e forçada nas três tabelas.
- RPC com `SECURITY DEFINER`, `search_path` seguro e execução concedida somente a `authenticated`, nunca a `anon`.

### Limite de acesso desta etapa

O projeto local está vinculado ao Supabase de referência `mkcwzpypmhgaigjhoruf`, mas o Supabase CLI não está instalado/disponível no PATH e não há token de acesso da CLI neste computador. Portanto, não foi possível consultar o histórico remoto nem executar os testes diretamente no banco de produção.

**Nenhuma migração foi executada ou alterada.** Não devemos aplicar migrações novamente às cegas.

### Consulta de auditoria criada

Foi criado o arquivo `supabase/snippets/pre_publication_audit.sql`. Ele contém consultas somente leitura para retornar:
- Histórico de migrações aplicadas.
- Estado de RLS das tabelas.
- Políticas e expressões atuais.
- Privilégios de `anon` e `authenticated`.
- Segurança e permissões da RPC.
- Ação da FK na exclusão da conta.

A consulta não modifica dados nem estrutura do banco.

**Próxima ação necessária:** abrir o SQL Editor do projeto Supabase `QR Ops`, executar o conteúdo de `supabase/snippets/pre_publication_audit.sql` e compartilhar os resultados. Com isso será possível comparar o estado real de produção com as oito migrações e fechar a auditoria de segurança sem risco de alteração acidental.

**Estado do Bloco 2 na auditoria de 15/11/2026:** revisão local concluída; a verificação remota foi registrada na atualização de 11/12/2026 abaixo.

## 11. Atualização da auditoria - 11/12/2026 (validação remota e revisão das pendências)

### Supabase remoto

A consulta foi executada no projeto `QR Ops` (`mkcwzpypmhgaigjhoruf`) em modo somente leitura. O histórico remoto contém as oito migrações versionadas, incluindo `20261207163458_revoke_public_execution_rls_auto_enable`.

Resultados confirmados:
- RLS habilitada e forçada em `qr_records`, `qr_sync_operations` e `qr_record_tombstones`.
- `qr_records` possui políticas SELECT, INSERT, UPDATE e DELETE limitadas a `auth.uid()`; UPDATE também valida `WITH CHECK`.
- As tabelas de operações e tombstones possuem políticas de leitura limitadas ao proprietário.
- A RPC `apply_qr_sync_batch(jsonb)` usa `SECURITY DEFINER`, `search_path` restrito e execução negada a `anon`, concedida a `authenticated`.
- A função interna `public.rls_auto_enable()` não pode ser executada por `anon` ou `authenticated`; o event trigger `ensure_rls` permanece habilitado.
- A FK `qr_records_author_id_fkey` utiliza `ON DELETE CASCADE`.

**Parecer:** os pontos consultados de RLS, permissões da RPC e exclusão em cascata estão coerentes com as migrações versionadas. Isso não substitui o teste de isolamento com duas contas reais.

### Validação do código pendente

- `flutter analyze` nos nove arquivos Dart alterados: sem problemas.
- `flutter test --reporter compact`: 146 testes aprovados e 2 ignorados; código de saída 0.
- `flutter build web --release`: concluído com sucesso. Permanece o aviso não bloqueante sobre a fonte CupertinoIcons.
- `dart format --output=none --set-exit-if-changed` nos nove arquivos: sem alterações necessárias.
- `git diff --check`: sem erros de whitespace.

### Arquivos locais de auditoria

Os scripts `_qr_ops_*.cjs`, a imagem `_qr_ops_pdf_page.png` e o teste auxiliar `test/_audit_pdf_emit_test.dart` são artefatos temporários usados na auditoria. Não fazem parte do produto e não devem ser incluídos no commit.

**Estado:** revisão técnica e validações automatizadas concluídas. Permanecem pendentes os testes manuais em dispositivos reais e a validação de autenticação/exclusão de conta em produção.