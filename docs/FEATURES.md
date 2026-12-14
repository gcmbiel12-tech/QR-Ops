# QR Ops — Matriz de funcionalidades

Legenda: **Implementado (automatizado)** = código e testes automatizados; **Parcial / validar plataforma** = existe implementação, mas falta validar hardware/plataforma; **Planejado** = não implementado.

| Área | Funcionalidade | Estado | Observações |
|---|---|---|---|
| Criar | Geração e personalização de QR | Implementado (automatizado) | Não alterar durante trabalho do leitor sem dependência comprovada. |
| Criar | Exportação PNG e PDF em resoluções suportadas | Implementado (automatizado) | Plano gratuito: até 1024 px tanto no PNG quanto na imagem incorporada ao PDF; capacidade Premium: até 2048 px. |
| Planos | Limite de criação em massa | Implementado (automatizado) | 50 itens por operação no gratuito e 500 na capacidade Premium; limite aplicado no parser antes do salvamento. |
| Planos | Modelos, paletas, molduras, cores e logo | Implementado no fluxo de criação | Opções gratuitas filtradas por capacidades; cores e logo personalizadas exigem capacidade Premium. A ativação real de Premium depende da Etapa 6. |
| Criar | Duplicar QR salvo | Implementado (automatizado) | Gera novo registro com payload e metadados; não altera o original. |
| Criar | Recriar/editar conteúdo a partir da biblioteca | Implementado no código | Carrega conteúdo, nome e descrição; tipos estruturados sem editor reverso são tratados como texto para preservar o payload. |
| Criar | Reutilizar configuração visual | Implementado no código | Preferência local restaurada após salvar; não é configuração visual individual por registro. |
| Criar | Pré-visualização ampliada | Implementado no código | Diálogo com zoom e deslocamento; a prévia compacta continua disponível. |
| Ler | Captura por câmera | Parcial / validar plataforma | Widget tests não validam câmera física. |
| Ler | Pausa após leitura e leitura novamente | Implementado (automatizado) | Coberto por testes do leitor; falta hardware real. |
| Ler | Lanterna e troca de câmera | Parcial / validar plataforma | Depende de hardware e capacidades reportadas pelo plugin. |
| Ler | Controle de zoom | Implementado (automatizado) / validar hardware | Controle normalizado Android/iOS; indisponível na Web por limitação do plugin. |
| Ler | Seleção e análise de imagem | Parcial / validar plataforma | Código restringe análise de imagem a Android/iOS; validar arquivos inválidos/cancelamento em dispositivos. |
| Ler | Interpretação de URL, telefone, e-mail, WhatsApp, Wi-Fi, vCard, SMS e texto | Implementado (automatizado) | Ações externas exigem confirmação; Wi-Fi não conecta automaticamente. |
| Histórico | Persistência local por SQLite/IndexedDB | Implementado (automatizado) | Confirmar reinicialização em plataformas reais. |
| Histórico | Busca e filtro por criado/lido | Implementado; teste de interface pendente | Filtro em memória sobre os últimos 100 registros carregados. |
| Histórico | Excluir registro individual | Implementado | Exige confirmação. |
| Biblioteca | Favoritos e categorias | Implementado no código / sync remoto pendente | Persistência SQLite/IndexedDB e contrato de sync atualizados; migration Supabase preparada, ainda não aplicada. |
| Conta | Resumo de armazenamento | Implementado no código | Exibe contagens locais, estimativa de conteúdo e fila/última sincronização quando autenticado; amostra limitada aos 10.000 registros mais recentes. |
| Conta | Exibição do plano gratuito | Implementado (automatizado) | Mostra o plano atual e seus principais limites para usuários autenticados, sem login ou com autenticação indisponível. Todos permanecem no Free até existir validação segura de Premium. |
| Dados | Exportação e exclusão controlada | Implementado no código | Exportação JSON da conta; limpeza de histórico e exclusão de QR Codes individuais/em lote com confirmação. Arquivos de entrada têm limites de tamanho validados antes da leitura dos bytes. |
| Profissional | Leitura em lote, sessão e exportação CSV | Planejado | Não incluir no leitor básico. |
| Plataforma | Câmera Web | Parcial / validar plataforma | Requer permissão e contexto de navegador compatível; build Web passou. |
| Plataforma | Android | Parcial / validar plataforma | Código presente; build APK bloqueado pela ausência de Android SDK neste ambiente. |
| Plataforma | iOS | Não validado neste checkout | Não existe diretório `ios/`; requer gerar/configurar alvo iOS e validar em macOS/dispositivo. |
| Plataforma | Câmera/galeria Windows | Não suportado pelo fluxo atual | Não declarar suporte sem implementação e testes próprios. |
| Cloud | Sincronização e cobrança | Desativado / não aprovado | Não ativar sem autorização. |

## Critério de status

Uma funcionalidade não é considerada concluída só por haver código: deve passar testes relevantes, documentar limites de plataforma e, quando depender de hardware, ter evidência de teste físico. Os estados desta tabela devem ser atualizados a cada release.

## Roteiro vigente

O planejamento de implementação, a ordem das próximas etapas e o status do que já existe estão centralizados em [ROADMAP_IMPLEMENTACAO.md](ROADMAP_IMPLEMENTACAO.md). Atualizar o roteiro a cada etapa concluída. A auditoria integrada está prevista para a última etapa.
