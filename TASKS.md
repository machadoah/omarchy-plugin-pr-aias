# TASKS — PRs rumo ao top 1

Backlog acionável derivado do [CHALLENGE.md](CHALLENGE.md). O objetivo é
transformar o PRs (`io.github.machadoah.prs`) no plugin de referência para
pull requests/GitHub no Omarchy, fechando os eixos em que `robzolkos.github`,
`karamble.omagihu`, `halmylyseas.github-status` e `viniciusfnery.github-inbox`
estão à frente hoje.

- **Atualizado em:** 29/12/2026
- **Base já entregue:** barra + painel (review requests/meus PRs), filtro
  persistente por dono com estado global, detalhe sob demanda, abrir/copiar/
  aprovar/merge/close confirmados, head pin, notificações em transições,
  i18n en/pt-BR, helper Python com cache privado e 29 testes.
- **Como ler:** cada task tem prioridade, esforço (`P` ≤ 1 dia, `M` 2–4 dias,
  `G` ≥ 5 dias), dependências e critério de aceite. Marque `[x]` ao concluir e
  rode `./tests/run.sh` + `omarchy plugin validate .` antes de fechar.

## Status


| Fase | Foco | Tasks | Feitas |
| --- | --- | --- | --- |
| P0 | Paridade mínima com os líderes | 12 | 8 |
| P1 | Review e ciclo completo do PR | 9 | 0 |
| P2 | Paridade estrutural e expansão | 8 | 0 |
| **Total** | | **29** | **8** |

---

## P0 — encostar nos líderes

### P0.1 Robustez de API e escala

- [x] **P0.1.1 — Backoff e respeito a rate limit no helper + painel** (`M`)
  - Área: `bin/prs-helper`, `Panel.qml`, `Model.js`, testes.
  - Fazer: backoff exponencial em falha (1m → 2m → 4m… teto 15m), ler
    `Retry-After` e `X-RateLimit-Reset`/`X-RateLimit-Remaining` do `gh`, pausar
    chamadas até o reset e expor `retryAt` no payload; não martelar o timer
    normal enquanto pausado.
  - Aceite: teste com `gh` fake respondendo 403/429 e header de reset; nenhuma
    chamada nova antes do horário; painel mostra “tentando de novo em …” e
    mantém o último dado bom; erro 404/401 continua distinto.
  - Feito: política persistida por conta (`policy-<login>.json`), backoff
    exponencial com teto, headers via `gh api --include`, cache stale servido
    durante a pausa, contagem regressiva no painel e 6 testes de helper.

- [ ] **P0.1.2b — Cache condicional (ETag/304) para endpoints REST** (`P`)
  - Depende: P1.3.1 (notificações REST).
  - Fazer: guardar ETag/Last-Modified por conta e enviar `If-None-Match`/`
    If-Modified-Since` nas chamadas REST (ex.: notificações), tratando 304 como
    resposta sem custo e sem disparar eventos; GraphQL search não oferece ETag,
    então o cache por fingerprint continua cobrindo o `list`.
  - Aceite: teste com `gh` fake devolvendo 304 não conta chamada nova, não
    altera `generatedAt` além do esperado e mantém permissões privadas.

- [x] **P0.1.2a — Fingerprint de conta no cache/estado** (`P`)
  - Área: `bin/prs-helper`, testes.
  - Feito: `gh auth status --json hosts` identifica a conta ativa sem ler token;
    cache, estado de eventos e política de backoff ficam em
    `cache-<login>.json`, `state-<login>.json` e `policy-<login>.json`;
    arquivos legados são removidos; testes de troca de conta e permissões.

- [x] **P0.1.3 — Paginação além de 100 PRs** (`M`)
  - Área: helper `list` (GraphQL search `pageInfo/endCursor`), `Panel.qml`,
    `maxItems`/limite.
  - Feito: busca em páginas de 100 até o limite configurável (padrão 50,
    máximo 300), deduplicação global por `repo#number`, cursor repetido
    interrompe o loop, `total*` preservados; erro de página seguinte devolve
    resultado parcial com `partial: true` sem envenenar cache/estado nem
    disparar eventos; 3 testes de paginação/erro parcial.
  - Aceite atendido: testes com fake paginado (2 páginas), duplicata entre
    páginas e falha na página 2; `maxItems` no manifest/schema e README
    atualizados.

- [x] **P0.1.4 — Orçamento de API visível e estados de erro ricos** (`P`)
  - Área: `Panel.qml` (header/rodapé), helper, i18n.
  - Feito: rodapé mostra `API restante/limite · resets HH:mm` da conta;
    `retrySeconds` atualiza a cada segundo e refaz a chamada quando zera;
    painel mostra erro + “tentando de novo em …” + idade do último dado;
    payload/Model normalizam `stale`, `partial`, `warning`, `retryAt`,
    `retrySeconds` e `rateLimit`; estados específicos para rate limit,
    timeout, não autenticado, `gh` ausente e parcial; i18n en/pt-BR.
  - Aceite atendido: testes de helper e modelo cobrem headers/rateLimit,
    stale, parcial, countdown e clamp de valores.

### P0.2 Busca, filtro e organização

- [x] **P0.2.1 — Busca ao vivo no painel** (`M`)
  - Área: `Panel.qml`, `Model.js`, `PanelKeyCatcher`.
  - Feito: `/` abre a barra de busca (campo `qs.Ui.TextField`, `PlainText`),
    filtro ao vivo por título, `owner/repo`, `#número` e autor com tokens
    múltiplos; `Enter` devolve foco à lista, `Esc` limpa e depois fecha;
    estado vazio “Nada encontrado”; seleção revalidada ao filtrar; contadores
    e resumo da barra não são afetados pela busca temporária; hint no rodapé.
  - Aceite atendido: testes de `filterByQuery`/`prMatchesQuery` e teste de
    QML sem AutoText (fontes estáticas).

- [x] **P0.2.2 — Focus mode multi-dono e ocultar/mutar repos** (`M`)
  - Depende: P0.2.1 (opcional para layout).
  - Área: `Panel.qml`, `Model.js`, `manifest.json` (schema/defaults),
    `shell.json`.
  - Feito: `Model.parseRuleList` valida `owner`, `owner/repo` e exceções `!`
    (dedupe, limite 100); `hidden` oculta org/repo com exceção explícita
    (`["acme","!acme/keep"]`) e repo explícito vence exceção; `focusMode`
    restringe por múltiplos `focusOwners` com regras negativas; pipeline do
    painel aplica dono → ocultos/foco → busca; barra, tooltip, contadores e
    notificações respeitam o escopo; menu de filtro ganhou toggle de foco e
    checkboxes de donos (multi-select); `F` alterna foco; rodapé mostra
    `Focus: on/off (n rules) · hidden: n`; settings `focusMode`, `focusOwners`
    e `hidden` no manifest/schema/README.
  - Aceite atendido: testes de parsing/validação, exceções de ocultação, foco
    multi-dono/negativo, `filterVisible` em linhas/eventos e troca de conta;
    verificado ao vivo (foco em `machadoah`, menu com checkboxes).

- [x] **P0.2.3 — Query customizável** (`P`)
  - Depende: P0.1.1/P0.1.3 para respeitar orçamento.
  - Área: manifest/schema (`authoredQuery`, `reviewQuery`), helper `list`,
    painel.
  - Feito: `--authored-query`/`--review-query` no helper; validação (≤300,
    sem controle, precisa de `is:pr`), acrescenta `archived:false` e
    `sort:updated-desc` quando faltam, fallback ao padrão com
    `queryWarning: "invalid_query"`; cache invalida quando a query muda; rodapé
    mostra a query customizada ativa e o aviso; README documenta exemplos.
  - Aceite atendido: query inválida não quebra o plugin, testes com fake
    GraphQL conferindo a string enviada e invalidação de cache.

- [x] **P0.2.4 — Agrupamento por owner/repo e ordenação extra** (`P`)
  - Área: `Model.js`, `Panel.qml`, manifest/schema (`sortBy`, `groupBy`).
  - Feito: `buildRows` agrupa por dono ou repositório com cabeçalhos de grupo
    e contagem mantendo navegação plana (`navIds`/`rowIndex`/`revealRow`);
    modos de ordenação `status`, `date` (criação), `updated` e `age`; `s`
    cicla ordenação, `g` cicla agrupamento, ambos persistidos em `shell.json`;
    seleção preservada; rodapé mostra `Group: ...`.
  - Aceite atendido: testes de `buildRows` agrupado, navegação e ordenação;
    verificado ao vivo no painel (grupos por dono e repositório).

### P0.3 Release de qualidade

- [ ] **P0.3.1 — README em inglês + documentação de settings/segurança** (`P`)
  - Fazer: README principal em inglês (manter `README.pt-BR.md` ou seção PT),
    tabela de settings, atalhos, instalação local, requisitos, remoção,
    orçamento/limitações, política de privacidade de notificação; atualizar
    links para `omarchy-plugin-pr-aias`.
  - Aceite: links internos/externos válidos; comandos de instalação/remoção
    testados; `omarchy plugin validate` ok.

- [ ] **P0.3.2 — Demo mode + screenshots do painel/detalhe/filtro** (`M`)
  - Área: helper (fixture/demo determinístico, sem rede/token), assets,
    README.
  - Fazer: `--demo` (ou env) servindo PRs fictícios ricos (failing, running,
    passing, draft, privado, review request, conflito, múltiplos owners),
    bloqueando ações mutantes; gerar `preview.png` da barra e capturas do
    painel/detalhe/filtro para o README.
  - Aceite: screenshots reproduzíveis com `omarchy agent look plugin`/harness
    offscreen; nenhum dado real/título privado nos assets; teste garante que
    demo nunca chama `gh` mutante.

- [ ] **P0.3.3 — CI no GitHub Actions + release/CHANGELOG** (`P`)
  - Fazer: workflow em push/PR rodando `tests/run.sh`, `omarchy plugin
    validate` (com Omarchy/Quickshell disponível ou passo condicional),
    conferindo manifest/i18n; criar `CHANGELOG.md`, tag `v0.2.0` e release com
    notas e instruções de instalação.
  - Aceite: CI verde no PR e na main; badge no README; release aponta para a
    tag correta do repo `omarchy-plugin-pr-aias`.

---

## P1 — review e ciclo completo do PR

### P1.1 Review inline leve

- [ ] **P1.1.1 — Pedir mudanças e comentar pelo detalhe** (`M`)
  - Depende: P0.1.1 (erros/rate limit).
  - Área: helper (`review` subcommand), `Panel.qml`, i18n, testes.
  - Fazer: `request-changes` com corpo de texto opcional (modal/editor inline
    ou input no painel) e `comment`; confirmação explícita; validar repo/número/
    corpo limitado; nunca passar corpo por shell; só habilitar quando o PR não
    é do próprio viewer; após sucesso refrescar detalhe/lista.
  - Aceite: testes com `gh` fake conferindo argv e recusa de input inválido;
    texto plain; confirmação/`Esc` cancela sem chamar `gh`; mensagens i18n.

- [ ] **P1.1.2 — Arquivos/diff resumido e contagem de comentários** (`M`)
  - Área: query `detail` (`files`/`changedFiles`, comments), helper, `Model.js`,
    `Panel.qml`.
  - Fazer: listar até N arquivos com additions/deletions (sem carregar diff
    completo no bar); separar comentários de discussão vs review inline quando
    a API fornecer; link para abrir o PR no GitHub.
  - Aceite: limite de itens/tamanho de resposta; estados “sem arquivos/parcial”;
    testes de parsing e render plain.

- [ ] **P1.1.3 — Threads de review e resolver/dismiss** (`G`)
  - Depende: P1.1.1/P1.1.2.
  - Fazer: buscar review threads do PR sob demanda, mostrar arquivo/linha/
    autor/estado (resolvida/pendente), permitir resolver/responder uma thread
    selecionada com confirmação e limites de tamanho; contar threads abertas.
  - Aceite: nenhuma thread carregada fora do detalhe; argumentos validados;
    rollback visual em erro; testes de paginação/limites e de mutations fake.

### P1.2 Ciclo completo do PR

- [ ] **P1.2.1 — Merge queue / auto-merge e delete-branch no merge** (`M`)
  - Depende: P0.1.1.
  - Fazer: quando o repo exigir merge queue, usar `gh pr merge --auto`/enfileirar
    em vez de falhar; expor “auto-merge” como ação confirmada; oferecer toggle
    “apagar branch” também no merge; mostrar estado “na fila/auto-merge
    habilitado”.
  - Aceite: testes com repo permitindo/não permitindo métodos e com erro de
    merge queue; `--match-head-commit` continua sendo usado; nunca `--admin`.

- [ ] **P1.2.2 — Reabrir, draft ↔ ready e editar título/descrição** (`M`)
  - Fazer: comandos `gh pr reopen`, `gh pr ready`, `gh pr edit --title/--body`
    (com input limitado e confirmação); estados e botões coerentes no detalhe.
  - Aceite: ações indisponíveis quando não fazem sentido (ex.: ready em PR já
    pronto); validação de tamanho; testes de argv e erros.

- [ ] **P1.2.3 — Labels, assignees e gerenciar reviewers** (`M`)
  - Fazer: listar labels/assignees/reviewers no detalhe, adicionar/remover com
    confirmação (`gh pr edit --add-label`, `gh pr edit --add-assignee`,
    `gh pr edit --add-reviewer/--remove-reviewer`), validar logins/labels.
  - Aceite: sem shell; limites de itens; testes com fake gh e casos inválidos;
    detalhe reflete mudança após refresh.

### P1.3 Inbox mínima

- [ ] **P1.3.1 — Notificações não lidas, mentions e issues atribuídas** (`M`)
  - Depende: P0.1.1/P0.1.2.
  - Fazer: buscar notificações (`gh api notifications` condicional) +
    mentions + issues atribuídas nos mesmos limites/segurança; seções novas no
    painel com contadores; escopo respeita filtro/ocultos; texto plain;
    `repo privado` protegido em notificação.
  - Aceite: payload encolhido/validado; inbox vazia não aparece; testes com
    fixtures e erro 304/rate limit.

- [ ] **P1.3.2 — Mark-read com confirmação e undo local** (`M`)
  - Depende: P1.3.1.
  - Fazer: marcar thread como lida (`PATCH /notifications/threads/{id}` ou
    `gh api` equivalente) com confirmação/undo local breve; nunca limpar tudo
    sem confirmação; atualizar contador/barra; estado local por conta.
  - Aceite: nenhuma mutation fora de confirmação; teste de dois cliques/undo;
    troca de conta não herda estado; privacidade preservada.

- [ ] **P1.3.3 — Merged/closed recentes e resumo diário** (`P`)
  - Fazer: seção “fechados/mergeados recentemente” (limite de tempo/itens) e
    opcional resumo “o que mudou hoje” no rodapé/tooltip; escopo filtrado.
  - Aceite: limites configuráveis (ou fixos documentados); não polui barra;
    testes de modelo para janela temporal/fuso.

---

## P2 — paridade estrutural e expansão

- [ ] **P2.1 — Multi-conta e GitHub Enterprise** (`G`)
  - Depende: P0.1.2.
  - Fazer: host configurável (HTTPS, sem path/porta), contas adicionais via
    `gh auth login --hostname`, seletor de conta/host no painel, caches/estados
    isolados por conta, links/URLs canônicos do host correto.
  - Aceite: nenhuma colisão de cache entre contas/hosts; validação de URL por
    host; testes com `gh` fake multi-host; README documenta limitações.

- [ ] **P2.2 — GitLab (glab) como segunda plataforma** (`G`)
  - Fazer: primeira versão ao lado do GitHub: `glab api` para MRs autorais e
    review requests, checks/pipelines e ações merge/close/approve/comment;
    seletor de plataforma/contas; i18n.
  - Aceite: abstração de provedor sem quebrar GitHub; testes fake `glab`;
    README com requisitos e escopos suportados.

- [ ] **P2.3 — Priorização tipo Docket (review clock, snooze/drain)** (`M`)
  - Fazer: separar “esperando por mim” de “esperando por outros”, ordenar por
    idade, marcar overdue por prazo configurável, drenar/snooze um PR até ele
    mudar (`updatedAt`/head), tudo persistido por conta e respeitando filtro.
  - Aceite: PR drenado volta quando muda; reset por conta; testes de modelo e
    estado; UI clara sem poluir a barra.

- [ ] **P2.4 — Fluxo local: worktree/checkout/abrir no editor-agente** (`M`)
  - Fazer: detectar checkout local do repo do PR selecionado, oferecer copiar
    `owner/repo#numero`, checkout/create worktree em diretório configurável
    (com validação de path/branch), abrir no editor/agente configurado.
  - Aceite: nenhum comando shell interpolado; caminhos/repos validados; ações
    só sob confirmação; testes com fake git/editor; nunca força reset em
    checkout sujo.

- [ ] **P2.5 — Relatório para agente / MCP opcional** (`M`)
  - Depende: P1.3/P2.3-ish (dados necessários).
  - Fazer: “Ask agent” gerando relatório JSON/Markdown limitado (texto do
    GitHub como dado não confiável, sem links clicáveis/instruções) e copiar
    prompt; opcional servidor MCP local somente leitura com token próprio,
    desligado por padrão.
  - Aceite: relatório escapa/neutraliza markup e limites; nenhuma ação de
    escrita exposta; toggle claro nas settings; testes de sanitização/payload.

- [ ] **P2.6 — Publicação no marketplace, verified, release e CHANGELOG** (`M`)
  - Fazer: submeter ao `plugins.omarchy.org`, corrigir o que o validador/
    revisor pedir, buscar snapshot `verified`, manter tags/releases e
    CHANGELOG; atualizar página no `machadoah-io`.
  - Aceite: plugin listado e instalável via `omarchy plugin add`, status
    verificado quando possível, README/preview refletindo a versão publicada.

- [ ] **P2.7 — i18n ampliado e RTL** (`M`)
  - Fazer: ampliar catálogos (pelo menos es/pt-BR além de en, idealmente os
    principais locales do Omarchy), espelhar setas/“voltar” e confirm hints com
    `Commons.I18n.rightToLeft`/`Util.readingKey`, formatar números/datas via
    `Commons.I18n`.
  - Aceite: teste de paridade de chaves en/pt-BR/es; fallback seguro; layout
    RTL sem sobreposição; QA com catálogos de exemplo.

- [ ] **P2.8 — Polimento de UI/UX e acessibilidade** (`P`)
  - Fazer: fechar dropdown de filtro ao clicar fora dele dentro do painel,
    linhas de filtro com alvo ≥ 44px, settings in-panel (refresh, badge, notify,
    filtro), opção de pinçar painel, foco/teclado/`aria` equivalentes QML,
    estados vazios refinados; testes QML offscreen de navegação/teclado.
  - Aceite: checklist de acessibilidade/design system do `omarchy-make-plugin`
    passa; testes QML cobrindo abrir/fechar/filtrar/detalhe/confirmar sem
    chamadas reais.

---

## Ordem recomendada (sprints)

1. **Sprint 1 (P0.1 + P0.3.1/3.3):** `P0.1.1 → P0.1.2 → P0.1.3 → P0.1.4` + README EN
   + CI. Entrega confiabilidade e base para todo o resto.
2. **Sprint 2 (P0.2 + P0.3.2):** `P0.2.1 → P0.2.3 → P0.2.4 → P0.2.2` + demo/
   screenshots. Entrega paridade de busca/filtro/layout com os líderes.
3. **Sprint 3 (P1.1 + P1.2):** review inline leve (`P1.1.1`, `P1.1.2`) e ciclo
   completo (`P1.2.1–P1.2.3`); threads (`P1.1.3`) em seguida se o orçamento
   permitir.
4. **Sprint 4 (P1.3):** inbox mínima + mark-read + merged/closed recentes.
5. **Sprint 5+ (P2):** multi-conta/Enterprise, GitLab, fila Docket, local/
   agentes, marketplace/verified, i18n/RTL e polimento final.

## Critério de pronto para “top 1”

- [ ] Todos os itens **P0** e **P1** concluídos com testes verdes e CI.
- [ ] README EN + previews reais + release + marketplace/verified.
- [ ] Paridade de recursos com `robzolkos.github`, `github-status` e
      `github-inbox` no fluxo diário (inbox, PRs, review, ações, busca/filtro),
      mantendo a confiabilidade e privacidade já entregues.
- [ ] Pelo menos um diferencial próprio claro sobre os líderes (ex.: filtro por
      dono persistente com estado global + merge head-pin + privacidade em
      notificação + i18n/RTL), documentado no README e no `CHALLENGE.md`.
