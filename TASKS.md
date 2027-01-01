# TASKS — PRs rumo ao top 1

Backlog acionável derivado do [CHALLENGE.md](CHALLENGE.md). O objetivo é
transformar o PRs (`io.github.machadoah.omarchy-plugin-pr-aias`) no plugin de referência para
pull requests/GitHub no Omarchy, fechando os eixos em que `robzolkos.github`,
`karamble.omagihu`, `halmylyseas.github-status` e `viniciusfnery.github-inbox`
estão à frente hoje.

- **Atualizado em:** 01/01/2027
- **Base já entregue:** barra + painel completos (review requests/meus PRs/
  inbox/recentes), filtro/foco/ocultos/busca, ações confirmadas e ciclo do PR,
  threads de review, multi-conta/Enterprise/GitLab, docket, fluxo local,
  relatório para agente + MCP opcional, i18n en/pt-BR/es com RTL, settings
  in-panel/pin/acessibilidade, cabeçalho PRaias com ações justificadas, helper
  Python com cache privado, 72 testes e fluxo QML offscreen.
- **Como ler:** cada task tem prioridade, esforço (`P` ≤ 1 dia, `M` 2–4 dias,
  `G` ≥ 5 dias), dependências e critério de aceite. Marque `[x]` ao concluir e
  rode `./tests/run.sh` + `omarchy plugin validate .` antes de fechar.

## Status


| Fase | Foco | Tasks | Feitas |
| --- | --- | --- | --- |
| P0 | Paridade mínima com os líderes | 12 | 12 |
| P1 | Review e ciclo completo do PR | 9 | 9 |
| P2 | Paridade estrutural e expansão | 7 | 7 |
| P3 | Top 1: release, paridade, GitLab e qualidade | 20 | 20 |
| P4 | Paridade GitLab final e aprofundamento | 15 | 15 |
| **Total** | | **63** | **63** |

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

- [x] **P0.1.2b — Cache condicional (ETag/304) para endpoints REST** (`P`)
  - Feito: cache por conta (`cache-<login>.json`, `600`) guarda
    `notificationsEtag` e `notificationsLastModified`; `fetch_notifications`
    envia `If-None-Match` e/ou `If-Modified-Since` conforme disponível; 304
    devolve os itens em cache com `inbox.notModified: true`, sem custo de
    rate limit, sem warning e sem disparar eventos; 200 atualiza os dois
    validadores; erro/rate limit preserva os validadores e cai no fallback
    existente; `generatedAt` continua vindo do fetch/cache do `list` (cache hit
    preserva, fetch novo atualiza como esperado); testes cobrindo ETag,
    Last-Modified isolado, ambos os headers, 304 sem eventos/rateLimit alterado,
    `generatedAt` em cache hit e permissões `600` de cache/estado.
  - Aceite atendido.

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

- [x] **P0.3.1 — README em inglês + documentação de settings/segurança** (`P`)
  - Feito: `README.md` em inglês (visão geral, screenshots, atalhos, tabela de
    settings, demo mode, arquitetura, segurança, remoção), `README.pt-BR.md`
    em português equivalente, links para `omarchy-plugin-pr-aias`, badges de
    CI/licença e estrutura atualizada.
  - Aceite atendido: links/comandos conferidos e `omarchy plugin validate` ok.

- [x] **P0.3.2 — Demo mode + screenshots do painel/detalhe/filtro** (`M`)
  - Feito: helper `--demo` / `OMARCHY_PRS_DEMO=1` com fixture determinística
    (múltiplos donos, failing/running/passing/draft/conflict/private), detail
    rico, todas as ações bloqueadas, zero `gh`/cache/estado; setting
    `demoMode` no painel; screenshots `assets/panel.png`, `assets/detail.png`
    e `assets/filter.png` gerados com dados fictícios (sem dados reais);
    teste garante ausência de chamadas ao `gh` em demo.
  - Aceite atendido: assets no README, modo demo testado.

- [x] **P0.3.3 — CI no GitHub Actions + release/CHANGELOG** (`P`)
  - Feito: `.github/workflows/test.yml` roda `./tests/run.sh` em push/PR;
    `CHANGELOG.md` com 0.2.0 e 0.1.0; versão do manifest em `0.2.0`; badge de
    CI no README; tag `v0.2.0` e release publicados no GitHub.
  - Aceite atendido: workflow commitado, release aponta para a tag do repo
    `omarchy-plugin-pr-aias`.

---

## P1 — review e ciclo completo do PR

### P1.1 Review inline leve

- [x] **P1.1.1 — Pedir mudanças e comentar pelo detalhe** (`M`)
  - Depende: P0.1.1 (erros/rate limit).
  - Área: helper (`review` subcommand), `Panel.qml`, i18n, testes.
  - Feito: comandos `comment` e `request-changes` no helper (`gh pr review
    --comment/--request-changes --body`, sem shell, corpo validado até 2000
    chars, caracteres de controle rejeitados, comentário obrigatório, pedir
    mudanças opcional, bloqueados em demo); atalhos `C`/`R` e botões no
    detalhe só quando o PR não é do viewer; compositor inline com `Enter`
    envia/`Esc` cancela, foco automático e scroll até o compositor; toast e
    refresh do detalhe/lista após sucesso; i18n en/pt-BR; testes de argv,
    validação, erro de auth, demo e fontes.
  - Aceite atendido.

- [x] **P1.1.2 — Arquivos/diff resumido e contagem de comentários** (`M`)
  - Área: query `detail` (`files`/`comments`/`reviewThreads`), helper,
    `Model.js`, `Panel.qml`.
  - Feito: query GraphQL busca `files(first:100)` e `reviewThreads(first:100)`;
    helper devolve `files` (até 50), `totalFiles`, `filesTruncated`,
    `inlineComments`, `inlineThreads`, `inlinePartial` e mantém `comments`
    (discussão); Model normaliza/limita a 50 arquivos; detalhe renderiza
    seção de arquivos (caminho elidido no meio, +/−, até 8 + contagem de
    restantes) e linha separada de comentários de discussão vs inline com
    marca de parcial; botão Open já abre o PR no GitHub; testes de parsing,
    truncamento, limites, demo e i18n.
  - Aceite atendido.

- [x] **P1.1.3 — Threads de review e resolver/dismiss** (`G`)
  - Feito: query `detail` (só ao abrir o PR) busca `reviewThreads(first:100)`
    com `id`, `isResolved`, `isOutdated`, `path`, `line`/`originalLine` e até 5
    comentários; helper devolve `threads` (até 50, ordenadas abertas primeiro),
    `openThreads`, `threadsTruncated` (parcial) e mantém contagens inline;
    Model normaliza limites (50 threads, 3 comentários, corpo 300 chars);
    comandos `resolve-thread`, `unresolve-thread` e `reply-thread` via
    mutations GraphQL (`resolveReviewThread`, `unresolveReviewThread`,
    `addPullRequestReviewThreadReply`) com thread ID validado, corpo obrigatório
    ≤2000 e demo bloqueado; painel mostra seção de threads com arquivo:linha,
    estado, autor, preview e contagem, seleção `j/k`/clique, `s` resolve/reabre
    com confirmação, `y` responde por compositor multilinha (`Ctrl+Enter`);
    erro não altera estado otimista e recarrega o detalhe (rollback); toasts e
    refresh; i18n en/pt-BR; testes de parsing, truncamento/limites, validação e
    mutations fake.
  - Aceite atendido.

### P1.2 Ciclo completo do PR

- [x] **P1.2.1 — Merge queue / auto-merge e delete-branch no merge** (`M`)
  - Depende: P0.1.1.
  - Feito: helper `merge --auto` e `--delete-branch`; quando `gh pr merge`
    falha com “merge queue”, refaz sem flag de método (mantendo
    `--match-head-commit` e opcionais) e devolve `queued: true`; painel ganhou
    toggles Auto-merge (`t`) e Delete branch (`d`) na confirmação de merge e
    toast `Queued merge`; detalhe busca `mergeQueueEntry`/`autoMergeRequest` e
    mostra “in merge queue #N”/“auto-merge on”; testes de `--auto`, retry de
    fila, delete-branch e erro de merge.
  - Aceite atendido.

- [x] **P1.2.2 — Reabrir, draft ↔ ready e editar título/descrição** (`M`)
  - Feito: comandos `reopen`, `ready` (com `--undo` para draft) e `edit`
    (`--title`/`--body`, validação título ≤256 sem controle, descrição ≤2000
    via `review_body`, recusa sem campos); botões no detalhe condicionais ao
    estado (Reopen só fechado; Mark ready/Convert to draft só aberto; Merge/
    Close/review ocultos em fechado); compositor de título (TextField,
    `Enter` envia) e descrição (TextArea, `Ctrl+Enter` envia) com scroll
    automático; toasts, refresh de detalhe/lista, demo bloqueado e testes de
    argv/validação.
  - Aceite atendido.

- [x] **P1.2.3 — Labels, assignees e gerenciar reviewers** (`M`)
  - Feito: query `detail` busca `labels(first:20)`, `assignees(first:10)` e
    refs removíveis de reviewers pedidos (`reviewRequestRefs`,
    `org/slug` para times); helper `edit` aceita `--add/remove-label`,
    `--add/remove-assignee`, `--add/remove-reviewer` (append, até 20 por flag,
    label ≤50 sem controle/dash inicial, login GitHub ou `org/team`/`@me`/
    `@copilot` validado, demo bloqueado); Model normaliza listas com limites;
    detalhe exibe Labels e Assignees; compositor `E` (Labels & people) alterna
    entre Labels/Assignees/Reviewers, lista itens removíveis com confirmação
    dedicada (`remove-label/assignee/reviewer`) e adiciona via `Enter`, com
    validação cliente, toasts e refresh do detalhe/lista; i18n en/pt-BR;
    testes de argv, limites, casos inválidos, demo e modelo.
  - Aceite atendido.

### P1.3 Inbox mínima

- [x] **P1.3.1 — Notificações não lidas, mentions e issues atribuídas** (`M`)
  - Feito: `list` passou a buscar também `mentions:@me` e
    `is:issue assignee:@me` na mesma query GraphQL (limites/paginação e
    segurança existentes) e notificações não lidas via REST
    `gh api --include notifications?all=false&per_page=50` com
    `If-None-Match` persistido no cache; 304 reutiliza o cache, erro/rate limit
    degrada mantendo cache e expõe `inbox.warning`; payload `inbox` normalizado
    e limitado a 30 itens por seção, só issue/PR com URL GitHub validada,
    `isPrivate` da notificação preservado; Model valida/identifica itens com
    `inbox:` (sem colidir com PRs), inclui owners no filtro, busca por
    título/repo/#/autor/reason/type e `buildRows` adiciona seções não vazias
    `notifications`/`mentions`/`assigned` com contadores; painel mostra as
    seções (ocultas quando vazias), respeita filtro/foco/ocultos/busca/sort/
    group, abre/copia URLs de issue/PR, texto PlainText e aviso de inbox;
    demo com inbox fictícia; i18n en/pt-BR; testes de fixtures, limite,
    304, rate limit sem cache, normalização e seções.
  - Aceite atendido.

- [x] **P1.3.2 — Mark-read com confirmação e undo local** (`M`)
  - Feito: comandos `mark-read --thread-id ID --confirm` (`PATCH
    /notifications/threads/{id}`) e `mark-all-read --confirm` (`PUT
    /notifications`) recusam sem `--confirm`, validam ID numérico, bloqueiam em
    demo e nunca passam por shell; sucesso remove do cache do helper e guarda
    snapshot por conta em `inbox-<login>.json` (arquivo `600`); `undo-read
    --thread-id ID|all` restaura localmente por 30s (`UNDO_WINDOW` 60s) sem
    mutation extra; `list` mescla restaurados em cache/stale/fresh; painel abre
    faixa de confirmação na lista (`m` lida, `M` todas, Enter/botão confirma,
    Esc cancela), remove localmente atualizando seções/contador/barra (badge
    attention e tooltip incluem não lidas), mostra toast com dica `u undo`
    clicável e timer de 8s; troca de conta usa cache/estado próprios; demo
    bloqueado; i18n en/pt-BR; testes de confirmação obrigatória, mutation args,
    undo/cache hit/expiração, mark-all, privacidade e isolamento por conta.
  - Aceite atendido.

- [x] **P1.3.3 — Merged/closed recentes e resumo diário** (`P`)
  - Feito: query `list` busca `recent` (`is:pr is:closed involves:@me
    archived:false sort:updated-desc`), helper normaliza até 20 itens
    (`merged`, `mergedAt`, `closedAt`, `isPrivate`, autor/estado) com
    `totalRecent`/`recentTruncated`; Model valida (`recent:` ids sem colidir),
    `filterRecent` aplica janela fixa de **72h** e exibe no máximo **10** itens
    ordenados pelo timestamp mais recente (limites documentados no README);
    `recentSummary` calcula “hoje” por fuso local/offset explícito; painel
    adiciona seção “Fechados / mergeados recentemente” respeitando filtro/
    foco/ocultos/busca/agrupamento, abre/copia a URL do PR e mostra resumo
    “Hoje: X mergeados · Y fechados” no rodapé e no tooltip da barra **sem**
    contar no badge/estado ativo (barra não poluída); demo com 2 recentes;
    i18n en/pt-BR; testes de helper (limite/truncamento) e modelo (janela,
    ordenação, limite, virada de dia e offsets UTC/-3/+2).
  - Aceite atendido.

---

## P2 — paridade estrutural e expansão

- [x] **P2.1 — Multi-conta e GitHub Enterprise** (`G`)
  - Feito: settings `host` (hostname HTTPS validado, sem scheme/path/porta;
    padrão `github.com`) e `account` (vazio = conta ativa do host); helper
    lê `gh auth status --json hosts` e expõe contas/hosts no payload (`host`,
    `account`, `accounts`); `resolve_identity` valida host/login, escolhe a
    conta ativa ou alterna via `gh auth switch --hostname HOST --user LOGIN`
    quando outra conta do mesmo host é selecionada; chamadas GraphQL/REST usam
    `--hostname` e ações usam `--repo HOST/OWNER/REPO` (padrão github.com
    mantém argv antigo); URLs canônicas, validação de URLs/checks/notificações
    e `open`/`copy` são por host; cache/estado/política/inbox usam chave por
    host+conta (`<login>` em github.com, `<host>_<login>` Enterprise) sem
    colisão nem vazamento entre contas; painel ganhou seletor de conta/host no
    cabeçalho (cicla identidades e persiste `host`/`account`, limpando dados e
    recarregando), envia identidade em list/detail/actions e valida com Model
    (`validHost`, `validUrl` por host, `normalizeAccounts`); manifest ganhou
    `host`/`account`; i18n en/pt-BR; testes fake multi-host (cache isolado,
    mesmo login em hosts diferentes, troca de conta, URLs/checks/detail,
    ações, mark-read, validação de host/URL) e modelo; README documenta
    requisitos, arquivos de cache e limitações.
  - Aceite atendido.

- [x] **P2.2 — GitLab (glab) como segunda plataforma** (`G`)
  - Feito: camada GitLab no helper via `glab api` (sem shell, `GITLAB_HOST` por
    host, `glab_missing`/erros classificados) com `--platform github|gitlab`
    em todos os comandos mantendo GitHub compatível (argv/keys antigos
    preservados); `resolve_gitlab_identity` usa `glab api user` e aceita
    `--host`/`--account`; `list` busca MRs autorais (`scope=created_by_me`) e
    review requests (`reviewer_username=<login>`), normaliza MR/pipeline
    (`head_pipeline`), cache/política isolados por plataforma+host+conta
    (`cache-gitlab_<host>_<login>.json`); `detail` busca MR + jobs do pipeline
    (checks por nome/estado/URL), descrição, labels, assignees, reviewers,
    branches e sha; ações `merge` (PUT merge com `sha` pin, `squash`,
    `merge_when_pipeline_succeeds`/auto e `should_remove_source_branch`),
    `close`, `reopen`, `approve`, `comment` (POST notes, corpo validado ≤2000);
    `request-changes`/edições/threads/inbox/ready retornam erro claro e são
    ocultados no painel GitLab; Model valida URLs MR/issue GitLab, hosts e
    plataforma; painel tem setting `platform`, seletor cicla plataforma+contas
    (GitHub `gh auth status` + GitLab ativo via `glab api user`), passa
    `--platform` e esconde ações não suportadas; manifest/settings e i18n
    (`error.glab_missing`); testes fake `glab` (list/detail/jobs/ações/cache/
    erros/URLs) e Model; README documenta requisitos, escopo e limitações.
  - Aceite atendido.

- [x] **P2.3 — Priorização tipo Docket (review clock, snooze/drain)** (`M`)
  - Feito: seções separam “Waiting for your review” (esperando por mim) de
    “Your pull requests (waiting on others)”; cada review request mostra
    `waiting <idade>` e `overdue` quando passa do prazo configurável
    `docketDueHours` (padrão 24h, 1–720); novo modo de ordenação `clock` ordena
    por `createdAt` mais antigo; footer mostra contagem de overdue e drenados
    sem alterar badge/estado ativo/tooltip da barra; `z` drena o PR selecionado
    até ele mudar e `Z` restaura todos os drenados; helper `docket-drain`
    guarda fingerprint `updatedAt`/`headSha` em `docket-<chave-da-conta>.json`
    (arquivo `600`, por plataforma/host/conta, inclusive `docket-gitlab_...`),
    filtra authored/reviewRequests em fresh/cache/stale e remove o dreno
    automaticamente quando `updatedAt` ou `headSha` muda (PR volta e pode
    notificar); `docket-undrain --all`/`--repo --number` restaura por conta;
    eventos são calculados sobre a lista filtrada; filtro/foco/ocultos/busca
    continuam aplicados; Model `docketInfo`/`docketOverdueCount` e
    `snoozedCount`; i18n en/pt-BR; testes de helper (drenar, cache hit, volta
    por updatedAt/head, isolamento/reset por conta, GitLab, validação/demo) e
    modelo (clock, overdue, dueHours, barra sem poluição).
  - Aceite atendido.

- [x] **P2.4 — Fluxo local: worktree/checkout/abrir no editor-agente** (`M`)
  - Feito: settings `localRoot` (padrão `~/Projects`, path absoluto ou `~/...`
    validado, sem `..`/controle) e `localEditor` (comando sem argumentos,
    nome no PATH ou executável absoluto, sem shell); `detail` recebe
    `--local-root` e detecta checkout local pelo `.git/config` (remote origin
    compatível com host/repo, GitHub/GitLab, até 200 entradas, sem seguir
    symlinks), informando `local.checkout/root/dirty/worktree/worktreeExists`;
    painel mostra `Local: path (clean/dirty)`, botões e atalhos `g` copiar
    `owner/repo#numero` (`copy-ref`), `l` abrir checkout local (`local-open`),
    `L` checkout da branch (`local-checkout --mode checkout`) e `w` criar
    worktree (`--mode worktree`, branch `pr-N`, path
    `<root>/<repo>-pr-N`), todos com faixa de confirmação e helper exigindo
    `--confirm`/bloqueado em demo; checkout recusa checkout sujo sem
    fetch/checkout/reset, worktree nunca usa reset/--force; git roda por argv
    (`GIT_TERMINAL_PROMPT=0`), editor via Popen `[editor, path]` sem shell;
    validação de repo/número/branch/path/editor; `localRoot` aceita lista
    separada por `:` (detecta em todos, cria worktree no primeiro); tecla `l`
    no detalhe tratada também no `onMoveRequested` (`dx > 0`) porque o
    `PanelKeyCatcher` consome `l`/Right como movimento horizontal; Model
    normaliza `local` e `parseAction` preserva `path`/`mode`; i18n en/pt-BR;
    testes fake git/editor (detecção, sujo, confirmação, checkout, worktree,
    editor, path fora do root, GitLab, múltiplos roots) e modelo.
  - Aceite atendido.

- [x] **P2.5 — Relatório para agente / MCP opcional** (`M`)
  - Feito: helper `agent-report --repo --number --format markdown|json
    --copy` busca o detalhe (GitHub/GitLab) e gera relatório limitado
    (`MAX_AGENT_REPORT_CHARS=16000`, descrição 1000, threads 8, arquivos 15,
    checks 10, labels 20) marcado como `untrusted` com aviso; todo texto do
    repositório é limpo (controle/bidi removidos), HTML escapado
    (`&lt;`/`&gt;`/`&amp;`), URLs desarmadas (`hxxps://`/`hxxp://`), esquemas
    `javascript:`/`data:` neutralizados e Markdown escapado (sem links
    clicáveis/instruções); JSON estruturado com schema
    `omarchy-prs-agent-report/v1`; `--copy` copia via `wl-copy` sem shell;
    painel adiciona botão/tecla `i` **Ask agent** e setting
    `agentReportFormat`; servidor MCP local opcional via `mcp-server` stdio
    (JSON-RPC por linha), desligado por padrão (setting `mcpEnabled: false` e
    exige `--enable`/`OMARCHY_PRS_MCP_ENABLED=1`) e token próprio
    (`--token`/`OMARCHY_PRS_MCP_TOKEN`, nunca gh/glab token; formato validado);
    expõe somente leitura `list_prs` e `get_pr_report` (sem merge/close/
    approve/comment/edit/mark-read/docket), com payloads sanitizados/limitados
    e erro para tools desconhecidas; i18n en/pt-BR; testes de sanitização,
    limites, defang, cópia, JSON, desligado/token e MCP initialize/tools/list/
    call/erro sem chamadas de escrita.
  - Aceite atendido.

- [x] **P2.6 — i18n ampliado e RTL** (`M`)
  - Feito: catálogo completo em **espanhol** (`i18n/es.json`, 313 chaves,
    plurais one/other), cobrindo `es-MX` pelo fallback de idioma base do
    `Commons.Translations`, além de en e pt-BR; demais locales do Omarchy caem
    em inglês por string com fallback seguro; teste de paridade en/pt-BR/es e
    formas plurais em `test_sources`; RTL com
    `LayoutMirroring.enabled: Commons.I18n.rightToLeft`, `mirrorArrows()`
    aplicado ao botão Voltar (`←`/`→`), setas de `pr.branches` e confirm hints
    (`←/→` no merge), mantendo o `PanelKeyCatcher`/direção de leitura para
    navegação; números/datas já formatados via
    `Commons.I18n.formatNumber`/`formatLocale`; QA visual com idioma `ar`
    (layout espelhado, sem sobreposição, voltar e setas invertidos) e restauração
    de `en`.
  - Aceite atendido.

- [x] **P2.7 — Polimento de UI/UX e acessibilidade** (`P`)
  - Feito: menus de filtro e settings agora são overlays opacos no topo do
    painel com backdrop único que fecha ao clicar fora dentro do painel;
    linhas de filtro/foco e settings com alvo de 44px; settings in-panel (` , `
    ou botão de engrenagem) para intervalo de refresh, badge, notificações
    (mestre e review/falhas/pronto), filtro de dono e pin; `p` fixa/solta o
    painel e `requestDismiss()` ignora cliques fora enquanto fixado (Esc/barra/
    IPC fecham explicitamente); `Accessible.role`/`Accessible.name` em botões,
    linhas de filtro/settings e cards de PR; estados vazios refinados com
    ícone, texto centralizado e ações “Limpar busca”/“Limpar filtro e foco”;
    harness QML offscreen (`tests/qml`, `tests/run_qml.sh`) exercita a
    `PanelKeyCatcher` real com dados demo (abrir/fechar, busca/filtro por
    teclado e clique fora, settings, pin, detalhe, confirmação de merge/close)
    sem chamadas reais de API.
  - Aceite atendido: design system/tema, `PlainText`, RTL, i18n, foco/teclado e
    validação do plugin cobertos; suíte QML offscreen passa com 38 checks.

---

## P3 — rumo ao top 1

### P3.1 Release, marca PRaias e previews

- [x] **P3.1.1 — Branding PRaias consistente** (`P`)
  - Feito: marca PRaias aplicada em manifest, READMEs, i18n, painel, tooltip e notificações.
  - Área: `manifest.json`, `README.md`, `README.pt-BR.md`, `i18n/*.json`,
    `Panel.qml`, `BarWidget.qml`.
  - Fazer: alinhar nome exibido do plugin para **PRaias** onde é marca
    (`manifest.name`/`barWidget.displayName`, títulos dos READMEs EN/PT, título
    do painel), mantendo “PRs”/“pull requests” apenas onde for termo genérico;
    revisar tooltip, notificações e alinhamento de chaves i18n.
  - Aceite: manifest validado, `omarchy plugin list` mostra PRaias, READMEs e
    painel usam a mesma marca, testes de catálogos i18n verdes.

- [x] **P3.1.2 — Atualizar previews e screenshots** (`P`)
  - Feito: assets/panel.png, detail.png e filter.png regenerados com a UI nova em modo demo.
  - Área: `assets/panel.png`, `assets/detail.png`, `assets/filter.png`,
    `preview.png`, READMEs.
  - Fazer: regenerar os previews em modo demo com o cabeçalho PRaias e as
    fileiras de botões justificadas/altura igual; incluir detalhe com ações e
    filtro; conferir recorte/tamanho e links nos dois READMEs.
  - Aceite: todas as imagens mostram a UI atual, sem dados reais/credenciais,
    e estão referenciadas corretamente.

- [x] **P3.1.3 — Release v0.3.0 com CHANGELOG e tag** (`P`)
  - Feito: manifest 0.3.0, CHANGELOG 0.3.0 e tag/release v0.3.0.
  - Depende: P3.1.1, P3.1.2.
  - Área: `manifest.json`, `CHANGELOG.md`, git tags/release GitHub.
  - Fazer: subir versão do manifest para `0.3.0`; registrar no CHANGELOG o
    ciclo P0–P2 e o polimento de UI (PRaias, cabeçalho/ações); criar tag
    `v0.3.0` e publicar release com notas e link dos previews.
  - Aceite: versão/tag/release batem, pipeline verde e `omarchy plugin update`
    entrega a versão nova.

### P3.2 Paridade com os superapps

- [x] **P3.2.1 — GitHub Actions no painel** (`M`)
  - Feito: comando extras + seção Actions com rerun/cancel confirmados e contadores no rodapé.
  - Depende: P0.1.1.
  - Área: `bin/prs-helper`, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: buscar workflow runs ativas/falhas relevantes para a conta/escopo
    ativo; mostrar seção/lista com workflow, branch/PR, estado e duração,
    contadores no rodapé sem poluir a barra; abrir log/URL validada e oferecer
    rerun/cancel com confirmação em dois passos; respeitar cache/rate limit,
    filtro/foco/ocultos, demo bloqueado e privacidade de repo privado.
  - Aceite: fixtures fake de runs failing/running/passed; ações com
    `--confirm`, argv sem shell e head/run pin; testes de modelo/helper e
    verificação QML de abertura/cancelamento.

- [x] **P3.2.2 — Alertas de segurança (Dependabot/code/secret scanning)** (`M`)
  - Feito: alertas Dependabot/code/secret scanning resumidos por severidade na seção Alerts.
  - Área: `bin/prs-helper`, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: resumo somente leitura por repositório/severidade (critical/high/
    medium/low) dos alertas acessíveis à conta; seção recolhível ou item de
    detalhe com contagem e links validados; cache/rate limit; nunca expor
    detalhes de repo privado em notificação/tooltip.
  - Aceite: normalização/limites de severidade e repo, URLs validadas,
    degradação graciosa sem escopo de segurança, demo sem chamadas e testes.

- [x] **P3.2.3 — Visão de repositórios e contribuições** (`M`)
  - Feito: cartão de insights (`v`) com repositórios, última release/commit e heatmap de 14 dias, cacheado separado.
  - Área: `bin/prs-helper`, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: adicionar visão sob demanda (tecla/menu) com repositórios recentes,
    última release/commit e resumo de contribuições (calendário/heatmap ou
    contagem por dia) para a conta ativa; respeitar host/Enterprise, cache por
    conta, limites e privacidade; não aumentar o custo do refresh normal.
  - Aceite: query limitada e paginada, cache isolado por identidade, UI
    PlainText, demo e testes de parsing/agregação/vazio/erro.

- [x] **P3.2.4 — Comentário inline em arquivo/linha** (`G`)
  - Feito: comando file-diff + janela de diff ao clicar no arquivo (linhas selecionáveis, j/k, Enter/I, duplo clique) e comentário inline ancorado em path/linha/head commit.
  - Depende: P1.1.3.
  - Área: helper (`inline-comment`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: no detalhe, expandir arquivo/hunk ou escolher linha elegível e
    enviar comentário inline ancorado no head commit exibido (validar path/linha/
    lado/commit); confirmação em dois passos, bloqueio em demo, rollback em
    erro, refresh de threads/contadores e i18n.
  - Aceite: mutation/endpoint correto para GitHub (e limitação explícita em
    GitLab), testes fake de sucesso/erro/validação/privacidade e fluxo QML de
    abrir compositor e cancelar/enviar.

- [x] **P3.2.5 — Dismiss de review e aprovação com comentário** (`M`)
  - Feito: reviewDetails no detalhe, dismiss-review confirmado e approve com corpo opcional.
  - Depende: P1.1.1.
  - Área: helper, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: listar reviews com ID/estado no detalhe; permitir dismiss de review
    (com motivo) e aprovar com corpo opcional, sempre confirmado; validar
    permissões/auto-review, bloquear demo, atualizar decisão de review e
    eventos após sucesso.
  - Aceite: comandos sem shell com alvo fixado ao head, testes de validação/
    permissão/demo e estados de erro sem deixar UI otimista.

### P3.3 Issues e inbox com ações

- [x] **P3.3.1 — Detalhe/preview de issue** (`M`)
  - Feito: comando issue-detail e visão de issue no painel com corpo, labels, responsáveis e comentários.
  - Área: helper (`detail --kind issue` ou comando dedicado), `Model.js`,
    `Panel.qml`, i18n, testes.
  - Fazer: abrir issue selecionada (atribuída/menção/notificação) em visão de
    detalhe sob demanda com título, estado, autor, descrição limitada, labels,
    assignees, contagem/últimos comentários e URL validada; cache curto por
    conta e PlainText sempre.
  - Aceite: normalização/limites, privacidade de issue privada, demo/erro/
    cache e testes de modelo/helper/QML.

- [x] **P3.3.2 — Ações em issues atribuídas** (`M`)
  - Feito: comandos issue-comment/state/edit e ações confirmadas de comentar, fechar/reabrir, labels e responsáveis.
  - Depende: P3.3.1.
  - Área: helper, `Panel.qml`, i18n, testes.
  - Fazer: comentar, fechar/reabrir, adicionar/remover label e assignee em
    issues do GitHub com confirmação em dois passos, validação de corpo/IDs e
    argv sem shell; refletir estado na inbox/seção e na barra; esconder no
    GitLab enquanto não suportado.
  - Aceite: testes fake de sucesso/erro/permissão/demo, limites de tamanho e
    atualização consistente de contadores/eventos.

- [x] **P3.3.3 — Inbox de notificações enriquecida** (`M`)
  - Feito: reason/tipo/idade visíveis, filtros y/t e tokens reason:/type: na busca, com Model.filterInbox testado.
  - Área: helper, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: exibir reason/tipo, idade, repo/owner e estado privado nas
    notificações; adicionar filtros/ordenação por reason/tipo e agrupamento
    coerente com o resto do painel; manter ETag/304, cache e limite de itens;
    garantir que busca/foco/ocultos respeitem esses campos.
  - Aceite: fixtures de todos os reasons suportados, filtros combinados com
    foco/ocultos/busca, texto PlainText e testes de modelo/helper.

- [x] **P3.3.4 — Ações de notificação: mute/unsubscribe** (`P`)
  - Feito: comando unsubscribe-thread com confirmação, remoção local e undo; atalho U.
  - Depende: P1.3.2.
  - Área: helper, `Panel.qml`, i18n, testes.
  - Fazer: adicionar mute/unsubscribe de thread de notificação com confirmação
    e rollback local/undo coerente com mark-read; validar thread ID, bloquear
    demo, isolar por conta e atualizar seção/contador sem esperar refresh.
  - Aceite: mutation REST/gh correta e argv-safe, testes de confirmação/erro/
    undo/isolamento de conta e fluxo QML.

### P3.4 GitLab completo

- [x] **P3.4.1 — Edição e ciclo de MR no GitLab** (`M`)
  - Feito: edit/ready GitLab (título, descrição, labels, responsáveis, revisores, draft/ready) e revoke approval.
  - Depende: P2.2.
  - Área: helper (`glab api`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: suportar editar título/descrição, labels/assignees/reviewers e
    draft/ready em merge requests via API REST/GraphQL do GitLab, com validação
    e confirmação; habilitar esses botões no detalhe GitLab e manter
    compatibilidade com caminhos aninhados/host customizado.
  - Aceite: testes fake de cada mutation, validação de campos/limites, erros
    de permissão e refresh de detalhe/lista.

- [x] **P3.4.2 — Review threads e mudanças pedidas no GitLab** (`G`)
  - Feito: discussões GitLab no detalhe + reply/resolve/unresolve e aprovação/revogação.
  - Depende: P3.4.1.
  - Área: helper, `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: buscar discussions/notas do MR com arquivo/linha/estado/resolução,
    permitir responder, resolver/reabrir, comentar inline quando a API
    permitir, aprovar/revogar aprovação e cobrir o equivalente a pedir
    mudanças; bloqueio explícito onde o GitLab não suportar.
  - Aceite: parsing/limites de threads, mutations fake de reply/resolve/approve,
    rollback em erro, demo bloqueado e fluxo QML de thread.

- [x] **P3.4.3 — Inbox e recentes no GitLab** (`M`)
  - Feito: todos GitLab como inbox com mark-read/undo e MRs recentes mergeados/fechados.
  - Depende: P2.2.
  - Área: helper (`glab api todos/...`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: buscar todos/notificações não lidas, menções/atribuições acessíveis e
    MRs mergeados/fechados recentes; normalizar seções/contadores, suportar
    marcar como lido (ou done/undo equivalente) com confirmação, cache por
    conta/host e respeito a filtro/foco/ocultos/docket.
  - Aceite: fixtures fake de todos/MRs recentes, ações confirmadas, isolamento
    de conta/host, privacidade e testes de modelo/helper.

- [x] **P3.4.4 — GitLab: queries, eventos, multi-conta e paridade final** (`M`)
  - Feito: queries extras validadas, eventos desktop no GitLab e descoberta multi-host/conta via config glab com cache isolado.
  - Depende: P3.4.1, P3.4.2, P3.4.3.
  - Área: helper, `Panel.qml`, `manifest.json`, i18n, testes.
  - Fazer: habilitar queries customizadas e eventos desktop (review/pipeline)
    no GitLab, descobrir e alternar múltiplas contas/hosts GitLab via `glab`
    com cache/estado isolados, e alinhar filtros/foco/ocultos/busca/docket ao
    GitHub; remover gradualmente os “não suportado no GitLab” do README.
  - Aceite: testes fake de multi-conta/host, queries validadas, eventos
    deduplicados e documentação de paridade atualizada.

### P3.5 Qualidade, testes e entrega

- [x] **P3.5.1 — QML offscreen: detalhe, review e ciclo do PR** (`M`)
  - Feito: fluxo QML offscreen cobre detalhe, threads, compositores, inline/dismiss/approve e ciclo do PR.
  - Área: `tests/qml/shell.qml`, `tests/qml/KeyboardPanel.qml`,
    `tests/run_qml.sh`.
  - Fazer: ampliar o fluxo offscreen para abrir detalhe, navegar threads,
    resolver/reabrir, responder, aprovar/pedir mudanças, merge/auto-merge/
    delete-branch, cancelar confirmações, reabrir/draft-ready e editar
    título/descrição com fake helper/processos.
  - Aceite: suíte QML cobre esses caminhos com checks determinísticos, sem rede/
    credenciais, e falha se algum fluxo/regressão quebrar.

- [x] **P3.5.2 — QML offscreen: inbox, docket, settings e local** (`M`)
  - Feito: fluxo QML cobre inbox/filtros/undo, docket, settings/pin, busca, insights e confirmações locais.
  - Área: `tests/qml/*`, `tests/run_qml.sh`.
  - Fazer: cobrir mark-read/mark-all com undo, docket drain/restore,
    busca/limpar busca, filtro/foco/ocultos, settings/pin, gerencial labels/
    pessoas, confirmações de local-open/checkout/worktree e estados vazios.
  - Aceite: fluxos com fake helper sem efeitos externos, contadores/estado
    verificados a cada passo e suíte estável em `QT_QPA_PLATFORM=offscreen`.

- [x] **P3.5.3 — Testes de layout, acessibilidade e regressão visual** (`M`)
  - Feito: testes de layout/altura/gaps justificados, PlainText, Accessible e paridade de catálogos no QML/fontes.
  - Área: `tests/qml/*`, `tests/test_sources.py`, talvez harness de screenshot
    offscreen.
  - Fazer: validar invariantes geométricas do cabeçalho/ações (sem sobreposição,
    fileira justificada, alturas iguais, elide correto) em larguras/escalas/
    locales en/pt-BR/es/ar; checar alvos ≥44px, foco/teclado, `Accessible.name`
    e PlainText; adicionar smoke visual se viável.
  - Aceite: teste pega regressão de sobreposição/altura/quebra de layout e roda
    no CI sem compositor real.

- [x] **P3.5.4 — QA final, docs e release dos recursos P3** (`P`)
  - Feito: suíte 84 testes + 145 checks QML verde, READMEs/CHANGELOG/TASKS atualizados e releases v0.3.0/v0.3.1.
  - Depende: P3.1–P3.4.
  - Área: READMEs, `CHALLENGE.md`, `TASKS.md`, `CHANGELOG.md`, CI, manifest.
  - Fazer: rodar `./tests/run.sh` + `omarchy plugin validate .` + checagem manual
    nos 3 idiomas/RTL; atualizar contagens de testes, screenshots, tabela de
    paridade vs líderes e CHANGELOG; preparar próxima versão (v0.4.0 ou
    conforme escopo) e revisar critérios de “top 1” do CHALLENGE/TASKS.
  - Aceite: suíte completa verde no CI, documentação e release coerentes com o
    código, e checklist de critério top 1 revisado ponto a ponto.

---

## P4 — paridade GitLab final e aprofundamento

### P4.1 Finalizar a paridade com o GitLab

- [x] **P4.1.1 — Lista de arquivos e diff no detalhe do GitLab** (`M`)
  - Feito: detalhe GitLab agora popula `files`/`additions`/`deletions`/`changedFiles` via changes (caminhos Unicode inclusos) e reutiliza a janela de diff.
  - Depende: P3.4.1, P3.2.4.
  - Área: `bin/prs-helper` (`cmd_detail_gitlab`, `cmd_file_diff`), `Model.js`,
    `Panel.qml`, i18n, testes.
  - Fazer: preencher `files`/`totalFiles`/`filesTruncated`/`additions`/
    `deletions`/`changedFiles` do MR via API de changes/diffs do GitLab, com
    limite/ordenação e caminhos Unicode; permitir clicar no arquivo no detalhe
    GitLab e abrir a mesma janela de diff do GitHub (linhas, números, `j/k`,
    `J/K`, comentário multi-linha quando aplicável).
  - Aceite: detalhe GitLab devolve arquivos reais/limitados; `file-diff` GitLab
    mostra patch e números de linha; demo cobre caminho com acento e MR grande;
    testes fake de parsing/truncamento/erro.

- [x] **P4.1.2 — Comentário inline e multi-linha no GitLab** (`G`)
  - Feito: inline-comment GitLab cria discussão em arquivo/linha e multi-linha via position/line_range com validação e fake glab testado.
  - Depende: P4.1.1.
  - Área: `bin/prs-helper` (`inline-comment`), `Model.js`, `Panel.qml`, i18n,
    testes.
  - Fazer: criar discussão inline em arquivo/linha e em intervalo multi-linha
    via API de discussões/positions do GitLab, validando path/linha/range/lado;
    habilitar o compositor na janela de diff GitLab, com confirmação, erro sem
    estado otimista e refresh de threads/contadores.
  - Aceite: single-line e multi-line funcionam no fake `glab`; ranges inválidos
    e caminhos Unicode cobertos; UI deixa de esconder/erro “not supported” no
    comentário inline GitLab; demo bloqueado e testes de rollback.

- [x] **P4.1.3 — Paridade de review no GitLab: request changes, dismiss e approve com comentário** (`M`)
  - Feito: request changes (comentário + revogar aprovação), dismiss (unapprove + comentário) e approve com comentário no GitLab.
  - Depende: P3.4.2.
  - Área: helper, `Panel.qml`, i18n, testes.
  - Fazer: definir e implementar equivalentes GitLab para pedir mudanças
    (ex.: comentário + revogar aprovação quando aplicável, com rótulo claro),
    dispensar/revogar review conforme API disponível, e aprovar com comentário
    (comentário + approve); validar permissões, bloquear demo e mostrar
    limitação explícita quando a API do GitLab não suportar.
  - Aceite: ações disponíveis no detalhe GitLab respeitam capacidades; testes
    fake de argv/endpoints, permissão, erro e demo; nenhuma mutation silenciosa.

- [x] **P4.1.4 — Issues no GitLab: detalhe e ações** (`M`)
  - Feito: issue-detail/comment/state/edit GitLab implementados com labels/assignees/notas e fluxo no painel.
  - Depende: P3.3.1, P3.3.2.
  - Área: helper (`issue-detail`, `issue-comment`, `issue-state`,
    `issue-edit`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: implementar detalhe de issue GitLab (título, estado, autor, descrição,
    labels, assignees, comentários recentes) e ações confirmadas de comentar,
    fechar/reabrir e adicionar/remover label/assignee; habilitar no painel para
    itens de issue GitLab.
  - Aceite: paridade de campos/limites/URLs/PlainText com GitHub; testes fake
    de cada endpoint, validação, erro/demo e fluxo QML de issue GitLab.

- [x] **P4.1.5 — Inbox GitLab completa: mentions, assigned, filtros e operações** (`M`)
  - Feito: todos GitLab classificados em notifications/mentions/assigned, filtros y/t e reason:/type:, mark-read/all/undo por conta; inbox até 100 itens.
  - Depende: P3.4.3, P3.3.3, P3.3.4.
  - Área: helper (`fetch_gitlab_inbox`, mark-read/undo), `Model.js`,
    `Panel.qml`, i18n, testes.
  - Fazer: separar todos pendentes em notificações/menções/issues atribuídas
    quando a API permitir (ou mapear reasons claramente), popular os contadores
    e seções, aplicar filtros `y`/`t` e tokens `reason:`/`type:` ao GitLab,
    suportar marcar todas como done/undo por conta e mostrar warning de
    cobertura; respeitar docket/foco/ocultos/privacidade.
  - Aceite: fixtures fake cobrindo 30+ todos, mentions/assigned, mark-read,
    mark-all, undo e isolamento por host/conta; UI sem seções vazias quando
    não houver dados e paridade de comportamento com GitHub no que a API
    suporta.

- [x] **P4.1.6 — Multi-conta no mesmo host GitLab e troca estável de identidade** (`M`)
  - Feito: hosts/contas GitLab da config do glab com cache isolado; troca no mesmo host não suportada pelo glab detectada com erro explícito e fallback documentado.
  - Depende: P3.4.4.
  - Área: helper (`read_gitlab_config_accounts`, `resolve_gitlab_identity`),
    `Panel.qml`, `manifest.json`, READMEs, testes.
  - Fazer: investigar/usar a config do `glab` para descobrir contas do mesmo
    host (quando disponível) e alternar a identidade correta por conta/host;
    persistir seleção, isolando cache/estado/policy/undo por conta; se o `glab`
    não permitir múltiplas contas no mesmo host, detectar e explicar a
    limitação na UI/README com fallback para host(s) configurado(s).
  - Aceite: testes fake de config com múltiplas contas no mesmo host e hosts
    distintos, troca de conta, caches separados, fallback explícito e nenhum
    vazamento de estado entre identidades.

- [x] **P4.1.7 — GitLab Actions/pipelines no painel** (`M`)
  - Feito: extras GitLab lista pipelines recentes, seção Actions e retry/cancel confirmados via API de pipelines.
  - Depende: P3.2.1, P3.4.1.
  - Área: helper (`extras`/novo comando), `Model.js`, `Panel.qml`, i18n,
    testes.
  - Fazer: listar pipelines/jobs recentes relevantes (MRs autorais/review e
    projetos configurados) com status, ref/branch, duração e link validado;
    oferecer retry/cancel confirmados (nos endpoints suportados), contadores no
    rodapé/seção Actions e cache/isolamento por conta; degradar graciosamente
    quando o token não tiver escopo.
  - Aceite: fixtures fake de pipelines running/failed/passed, ações
    confirmadas com endpoint/método corretos, demo bloqueado e testes de
    modelo/helper/QML.

- [x] **P4.1.8 — GitLab insights e alertas de segurança (com fallback honesto)** (`M`)
  - Feito: extras GitLab traz projetos recentes, releases/commits, pipelines e vulnerability findings; fallback not_supported quando não permitido.
  - Depende: P3.2.2, P3.2.3, P3.4.4.
  - Área: helper (`extras` GitLab), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: preencher o cartão de insights com projetos recentes/pipelines/
    releases/commits disponíveis no GitLab e, quando a API/permissão permitir,
    vulnerabilidades/alertas por severidade; quando não houver endpoint/escopo,
    devolver `warning: not_supported` sem quebrar e explicar na UI/README.
  - Aceite: `extras --platform gitlab` devolve dados reais normalizados ou
    fallback explícito; heatmap/lista funcionam com dados GitLab; testes fake
    de sucesso/parcial/403/404/demo.

### P4.2 Aprofundar o que já existe

- [x] **P4.2.1 — Actions em detalhe: jobs, logs e rerun de falhos** (`M`)
  - Feito: action-detail lista jobs com estado/links, rerun failed (--failed) confirmado e logs abertos por URL validada.
  - Depende: P3.2.1.
  - Área: helper (`actions`/`extras`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: ao abrir/selecionar um run, buscar jobs com nome/status/duração e
    link de log validado; permitir rerun de jobs falhos (`--failed` quando
    disponível) e filtros por workflow/estado; respeitar cache/rate limit,
    limites e privacidade de repo privado.
  - Aceite: testes fake de jobs/rerun-failed/logs/erros; UI mostra detalhe sem
    poluir a lista principal; demo com run grande/estresse.

- [x] **P4.2.2 — Alertas de segurança com detalhe e ações** (`M`)
  - Feito: detalhe de alerta, dismiss/reopen confirmados em Dependabot/code scanning/secret scanning com fallback de permissão.
  - Depende: P3.2.2.
  - Área: helper (`extras`/ação de alerts), `Model.js`, `Panel.qml`, i18n,
    testes.
  - Fazer: detalhe do alerta (pacote/regra, severidade, estado, CVE/URL),
    filtro por severidade/tipo/repo e ação confirmada de dismiss/reopen quando
    a API permitir; manter somente leitura quando o token não tiver permissão;
    agrupar por repo/severidade no contador.
  - Aceite: testes fake de dismiss/reopen/permissão/erro/demo, limites e
    privacidade; UI acessível por teclado/click e sem expor repo privado em
    notificações.

- [x] **P4.2.3 — Issues mais profundas: timeline, paginação e seleção de labels/pessoas** (`M`)
  - Feito: issue detail com timeline/stateReason, mais comentários, labels/assignees disponíveis e picker no compositor.
  - Depende: P3.3.1, P3.3.2.
  - Área: helper (`issue-detail`/`issue-edit`), `Model.js`, `Panel.qml`, i18n,
    testes.
  - Fazer: paginar/buscar mais comentários e eventos da timeline (limites),
    mostrar estado/razão de fechamento, oferecer picker com labels/assignees
    existentes no repo (não só texto livre), ações de copiar link/abrir e
    permitir reabrir/fechar com motivo quando suportado; manter PlainText e
    privacidade.
  - Aceite: fixtures de issue longa com 20+ comentários/timeline e labels
    disponíveis; testes de paginação/limites/validação e QML de picker/ações;
    labels/assignees atuais continuam funcionando.

- [x] **P4.2.4 — Insights mais ricos: heatmap interativo e filtros de repositório** (`M`)
  - Feito: insights com heatmap clicável, dia selecionado, filtro de repositórios, links de release/commit e cache/atualização visíveis.
  - Depende: P3.2.3.
  - Área: helper (`extras`), `Model.js`, `Panel.qml`, i18n, testes.
  - Fazer: heatmap com seleção/inspeção por dia e totais por período (7/14/30
    dias se disponível), busca/filtro de repos no cartão, abrir release/commit
    com URL validada, indicar cache/última atualização e erro parcial sem
    perder o último dado bom; manter custo de API separado do refresh normal.
  - Aceite: testes de dados parciais/erro/cache e QML de teclado/click no
    heatmap/filtro; demo `large-pr`/`stress` mostra 6 repos e 8 semanas sem
    overflow.

- [x] **P4.2.5 — Inbox e notificações mais profundas** (`M`)
  - Feito: notificações até 100/página, subjects Release/Discussion/CheckSuite, filtros de reason/tipo no menu e mute em lote (b).
  - Depende: P3.3.3, P3.3.4.
  - Área: helper (`fetch_notifications`, mark-read), `Model.js`, `Panel.qml`,
    i18n, testes.
  - Fazer: paginar além de 30/50 notificações dentro de limite configurável,
    suportar mais tipos de subject (release/security/discussion/check suite)
    com fallback seguro, expor filtros de reason/tipo também no menu de
    filtro (não só atalhos), agrupar por repo/owner e oferecer mute/unsubscribe
    em lote; manter ETag/304 e privacidade.
  - Aceite: fixtures com >50 notificações/tipos variados, paginação/dedupe,
    filtros combinados com foco/ocultos/busca, testes de UI e fallback para
    subject desconhecido.

- [x] **P4.2.6 — Relatório para agente e MCP cobrindo os novos recursos** (`M`)
  - Feito: agent report inclui review details; MCP read-only ganhou list_issues/get_actions/get_alerts/get_insights sanitizados.
  - Depende: P2.5, P3.2, P3.3, P4.1.1.
  - Área: helper (`agent-report`, `mcp-server`), `Model.js`, `Panel.qml`,
    READMEs, testes.
  - Fazer: incluir no relatório/MCP resumo sanitizado de issues, Actions,
    alertas de segurança, insights e arquivos/diff (limites e defang mantidos),
    expor tools read-only adicionais apenas se fizer sentido (`list_issues`,
    `get_issues_report`, `get_actions`, `get_alerts`) e nunca mutations;
    atualizar documentação de schema/limites.
  - Aceite: testes de sanitização/limites/JSON/MCP initialize/tools/list/call
    para os novos dados; nenhuma tool de escrita; relatório Markdown/JSON
    continua compatível e limitado.

- [x] **P4.2.7 — QA visual/acessibilidade e performance dos fluxos profundos** (`M`)
  - Feito: fluxo QML offscreen ampliado para 162 checks e documentação/limites atualizados.
  - Depende: P3.5.1–P3.5.3, P4.1.1.
  - Área: `tests/qml/*`, `tests/test_sources.py`, scripts de QA, READMEs.
  - Fazer: ampliar o fluxo QML offscreen para diff/issue/insights/filtros
    novos e adicionar checagens de acessibilidade/geometria (alvos, foco,
    elide, sem overflow) nos cenários demo `large-pr`/`large-inbox`/`stress`;
    medir tempo/tamanho de payload dos cenários grandes e registrar limites;
    manter suíte determinística e CI verde.
  - Aceite: suíte QML cobre os novos fluxos com ≥160 checks, testes estáticos
    verificam manifest/i18n/skill, demo stress renderiza sem erros/overflow e
    tempos ficam documentados.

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
   agentes, i18n/RTL e polimento final.
6. **Sprint 6 (P3.1 + P3.5.3):** branding PRaias, previews, release v0.3.0
   e testes de layout/acessibilidade.
7. **Sprint 7 (P3.2 + P3.5.1):** Actions, security alerts, repositórios/
   contribuições, review inline/dismiss e testes QML de detalhe/review.
8. **Sprint 8 (P3.3 + P3.5.2):** detalhe/ações de issues, inbox enriquecida,
   mute/unsubscribe e testes QML de inbox/docket/settings/local.
9. **Sprint 9 (P3.4 + P3.5.4):** GitLab completo, QA final, docs e release
   v0.4.0.
10. **Sprint 10 (P4.1.1–P4.1.4):** arquivos/diff GitLab, comentário inline e
    multi-linha, paridade de review e issues GitLab.
11. **Sprint 11 (P4.1.5–P4.1.8):** inbox GitLab completa, multi-conta no mesmo
    host, pipelines/Actions e insights/alertas com fallback.
12. **Sprint 12 (P4.2.1–P4.2.7):** aprofundar Actions, alertas, issues,
    insights, inbox, agente/MCP e QA visual/performance; release seguinte.

## Critério de pronto para “top 1”

- [ ] Todos os itens **P0**, **P1**, **P2**, **P3** e **P4** concluídos com
      testes verdes e CI.
- [ ] README EN + previews reais + release + CHANGELOG.
- [ ] Marca PRaias consistente no manifest, READMEs, painel e previews.
- [ ] Paridade de recursos com `robzolkos.github`, `github-status` e
      `github-inbox` no fluxo diário (inbox, PRs, review, ações, busca/filtro,
      issues/Actions/repos e GitLab), mantendo a confiabilidade e privacidade
      já entregues.
- [ ] Pelo menos um diferencial próprio claro sobre os líderes (ex.: filtro por
      dono persistente com estado global + merge head-pin + privacidade em
      notificação + i18n/RTL), documentado no README e no `CHALLENGE.md`.
