# CONTEXT — Plugin "PRs" para Omarchy

Documento de contexto levantado em **29/12/2026** a partir do catálogo público
[plugins.omarchy.org](https://plugins.omarchy.org/?text=PRs&sort=hearts), do
`catalog.json` e da API de engajamento (`hearts` / `copies` / `views`).
Os números mudam com o tempo; o que importa aqui são os padrões e as lacunas.

---

## 1. Snapshot do marketplace

- **6.380 plugins** no catálogo (`generatedAt: 2026-12-29T23:39:46Z`).
- Kinds: 5.287 bar widgets, 492 services, 332 overlays, 184 panels, 53 bars.
- **455 plugins em Developer Tools** (399 são bar widgets).
- 3.906 verificados / 2.420 não verificados.
- 5.634 têm imagem de preview.
- A busca textual do site usa correspondência curta/fuzzy: buscar `PRs`
  retorna só **19 plugins**, e vários são falsos positivos (`hyprscroll2d`,
  night lights, `fittrack`). Ou seja: **não existe um plugin chamado
  simplesmente "PRs"** e a busca por "PRs" é dominada por acaso lexical.

### 1.1 Resultado exato de `?text=PRs&sort=hearts`

| # | Plugin (id) | Nome | Hearts | Copies | Stars | Veredito |
|---|---|---|---|---|---|---|
| 1 | `io.github.kirollosatef.hyprscroll2d` | Hyprscroll2D | 34 | 355 | 19 | falso positivo (hy**prs**croll) |
| 2 | `io.github.pedroolivy.ci-ping` | CI Ping | 13 | 13 | 0 | PR + CI, autor |
| 3 | `io.github.marioxabel.hyprsunset` | Hyprsunset Night Light | 7 | 118 | 3 | falso positivo |
| 4 | `contra.nightlight` | Sunset Night Light | 6 | 0 | 2 | falso positivo |
| 5 | `sviat.nightlight` | Night Light | 6 | 0 | 1 | falso positivo |
| 6 | `karamble.omagihu` | Omagihu | 5 | 13 | 2 | GitHub radar completo |
| 7 | `reidenxerx.dusk` | Dusk | 4 | 41 | 4 | falso positivo |
| 8 | `halmylyseas.github-status` | GitHub Status | 4 | 56 | 2 | dashboard GitHub |
| 9 | `io.github.travisjeffery.gh-prs` | GitHub PRs | 3 | 22 | 0 | PRs autor (merge/close) |
| 10 | `viniciusfnery.github-inbox` | GitHub Inbox | 2 | 11 | 2 | inbox + preview + merge |
| 11 | `io.github.snuffomega.gitearchy` | Gitearchy | 2 | 7 | 1 | PRs/CI no **Gitea** |
| 12 | `io.github.joshuaswarren.shiplog` | Shiplog | 1 | 4 | 0 | log do que foi entregue hoje |
| 13 | `io.github.jeremylongshore.docket` | Docket | 1 | 4 | 0 | fila de obrigações de PR |
| 14 | `lorenzo-vecchio.github` | GitHub Repos | 1 | 19 | 0 | repos + inbox + clone |
| 15 | `mulm.github` | GitHub | 1 | 10 | 0 | repos locais + GitHub |
| 16 | `aeron-gh.github-watch` | GitHub Watch | 0 | 4 | 1 | feed de PRs/issues |
| 17 | `42lizard.github-tracker` | GitHub Tracker | 0 | 6 | 0 | issues/PRs assinados |
| 18 | `snax2.fittrack` | FitTrack | 0 | 3 | 0 | falso positivo (PRs de academia) |
| 19 | `io.github.6-nine.github-prs` | GitHub Pull Requests | 0 | 0 | 0 | PRs de **um** repo, merge |

### 1.2 Ecossistema GitHub/Dev mais amplo (fora da busca "PRs")

Estes não aparecem em `text=PRs`, mas são a concorrência real e referência de
qualidade:

| Plugin | Nome | Hearts | Copies | Stars | Foco |
|---|---|---|---|---|---|
| `robzolkos.github` | GitHub | **61** | **1.215** | **69** | dashboard completo (inbox, reviews, PRs, issues, Actions, repos, contribuições) |
| `io.github.qempexe.dev-stats` | Dev Stats | 26 | 253 | 0 | heatmap multi-plataforma (GitHub/GitLab/Gitea/Forgejo) |
| `io.github.ricky.ghstats` | GitHub Stats | 10 | 39 | 3 | heatmap + inbox |
| `io.github.edgarsilva.gitlab-ci` | GitLab CI | 6 | 33 | 1 | MRs + CI no GitLab |
| `io.github.broken-branch.kanban` | Kanban for GitHub | 6 | 21 | 1 | issues/PRs como kanban |
| `jankeesvw.github-build-monitor` | GitHub Build Monitor | 5 | 0 | 12 | build da `main` + notificação |
| `karamble.omagihu` | Omagihu | 5 | 13 | 2 | radar developer-centric + daemon + MCP |
| `halmylyseas.github-status` | GitHub Status | 4 | 56 | 2 | dashboard solo maintainer |
| `io.github.travisjeffery.gh-prs` | GitHub PRs | 3 | 22 | 0 | PRs autor + merge/close |
| `pl0xuee.pingarchy` | Pingarchy | 3 | 4 | 1 | notificações GitHub (reviews, mentions, CI, security) |
| `io.github.matiacone.omarci` | Omarci | 3 | 4 | 1 | GitHub Actions (logs, retry, cancel) |
| `torugo.github-pr-status` | GitHub PR Status | 2 | 19 | 1 | PRs autor + checks + stacks |
| `viniciusfnery.github-inbox` | GitHub Inbox | 2 | 11 | 2 | inbox + preview + merge/comment |
| `joshuagemvicente.github` | GitHub | 2 | 28 | 2 | atividade, filas, Projects, multi-conta |
| `tcballard.github` | GitHub (Panel) | 2 | 21 | 5 | workspace maintainer (painel, não bar) |
| `io.github.mrosati84.github-notifications` | GitHub Notifications | 2 | 14 | 0 | só notificações não lidas |
| `io.github.bselleslagh.gh-actions` | GitHub Actions | 1 | 11 | 3 | runs de Actions |
| `io.github.snuffomega.gitearchy` | Gitearchy | 2 | 7 | 1 | PRs/reviews/CI no Gitea |
| `io.github.jeremylongshore.docket` | Docket | 1 | 4 | 0 | fila de obrigações de PR |
| `lorenzo-vecchio.github` | GitHub Repos | 1 | 19 | 0 | repos, inbox, clone/abrir no editor |

---

## 2. O que os principais têm

### 2.1 Baseline comum (quase todos)

- **Bar widget** com ícone (Octocat / PR / CI) + contagem e estado por cor
  (falha/running/pending), tooltip.
- **Autenticação via `gh` CLI** — nunca guardam token próprio; dependem de
  `gh auth login` (alguns pedem `jq`, `wl-copy`, `xdg-open`).
- **Painel/popup** (`Panel` / `PopupCard` / `KeyboardPanel` do `qs.Ui`) com
  listas: reviews pedidos, meus PRs, notificações, issues atribuídas,
  mentions, fechados recentemente, repositórios.
- **Navegação por teclado**: `j/k` ou setas, `Enter` abre, `r` refresh,
  `Esc` fecha, `/` busca, às vezes `m` mark-read / merge.
- **Polling** entre 60 s e 15 min, com backoff/rate-limit awareness; alguns
  com cache em disco e fingerprint da conta.
- **Notificações desktop** em transições (CI começou/passou/falhou, review
  pedido, PR pronto para merge), com deduplicação entre monitores.
- **Estados de erro explícitos**: `gh` ausente, não logado, offline,
  rate-limited, erro da API — mantendo o último dado bom visível.
- **Configuração via `shell.json`** com `barWidget.defaults` + `schema`
  (aparece na UI de settings do Omarchy) e/ou settings in-panel.
- **Segurança**: texto do GitHub como `PlainText`, validação de URL
  (`https://github.com/`), sem shell interpolation, ações destrutivas com
  confirmação e merge pinado ao head commit (`--match-head-commit`).
- **README forte** com preview, instalação, controles, settings, API budget,
  segurança e remoção; maioria MIT/ISC.
- **Testes** (os melhores): testes de helper com mock de `gh`, testes de
  modelo em Node/Python, testes QML offscreen, `omarchy plugin validate`.

### 2.2 Matriz de features dos principais concorrentes de PR

| Plugin | Auth/dados | Foco | Barra mostra | Ações | Notifica | Settings | Diferenciais |
|---|---|---|---|---|---|---|---|
| **robzolkos.github** (61h) | `gh api` + helper shell + `jq`, GraphQL+REST, cache por fingerprint | Inbox completo + repos + Actions + contribuições | Octocat, alerta configurável (tudo novo / só falhas), dot, animação | Abrir webapp, mark read, mark all read (2 cliques), dismiss falha, Ask agent | Falhas de Actions | Schema com ~18 opções + settings in-panel | Mais completo e popular; multi-seção; i18n (só `en.json`); testes extensos; GitHub Enterprise experimental |
| **pedroolivy.ci-ping** (13h) | `gh api graphql`, 1 request/poll | CI dos PRs autor | contagem + hourglass/red cross | Abrir PR, pin, bell on/off | 3 pings: started/passed/failed, nunca repete, privacidade em repo privado | `notify`, `pollSeconds`, `notifyStarted` | Privacidade de notificação; merge dos últimos 24h; read-only |
| **karamble.omagihu** (5h) | Daemon Go + token próprio (read-only) + `gh` seed; MCP | Radar "o que está esperando por mim" + risco local | marca que acende por severidade | Abrir, alerts, MCP tools, Wake-me-when | 4 domínios (reviews, broken, inbox, local) | Muitas; kill switch | Multi-conta + Enterprise; worktrees locais; rate discipline; MCP para agentes; build Go obrigatório |
| **halmylyseas.github-status** (4h) | `gh api` GraphQL+REST, ETag 304 | Dashboard solo maintainer | glyph + count pill, recolore com falha/review | Abrir no browser | — | 4 opções no schema | Sem cache em disco; custo de API documentado; testes QML/host contract |
| **travisjeffery.gh-prs** (3h) | `bin/gh-prs` via `gh`, GraphQL search | PRs autor | badge de falhas (configurável) | Abrir, copiar link, **merge** (squash/merge/rebase), **close**, delete branch | — | `badge`, `badgeDrafts`, `interval`, `query` (search custom, ex. review-requested) | Ordenação por status/data, agrupado por owner; detalhe rico; confirmação e head pin; demo mode |
| **viniciusfnery.github-inbox** (2h) | `fetch.sh`/`notify.sh` com `gh` + `jq` | Inbox + preview de PR/issue | octocat + workload count, urgente | Abrir, dismiss/undo, **comentar**, **merge** | Novas notificações/mentions | Schema + settings in-panel + hidden/focus orgs/repos | Preview com descrição/comentários; focus mode; IPC; fuzzy find; org/repo filtering |
| **torugo.github-pr-status** (2h) | Python stdlib + `gh api` | PRs autor (inclui drafts) | contagem + running/failure/stale | Abrir, copiar URL/ref (`C`/`Shift+C`) | Pronto para merge | Cache + limites duros | Agrupamento de **stacks**; barra proporcional de checks; discussion vs inline comments; limites de recurso e cache 2 MiB |
| **snuffomega.gitearchy** (2h) | CLI `gitea-collect` + jq | PRs/reviews/CI no **Gitea** | resumo (falhas, reviews, running, ready) | Abrir | Transições, sem flood no login | `refreshIntervalSec`, URL, notify toggles, hidden repos | Único focado em Gitea self-hosted; picker de repos; read-only; retry/estado |
| **io.github.6-nine.github-prs** (0h) | `gh` via argumentos validados, timeouts | PRs de **um** repositório | contagem de PRs abertos | Abrir, **merge** (3 métodos), delete branch, trocar repo | Merge realizado | `repo`, `mergeMethod`, `deleteBranch`, `refreshIntervalSec` | Picker de repo; IPC; limites de output/processo; foco em segurança |
| **io.github.jeremylongshore.docket** (1h) | GraphQL com token local (não argv) | Fila de obrigações (review / bloqueado / pronto) | contagem/ação | Abrir, drenar (snooze até mudar) | Transições | — | **Review clock**/overdue; lanes oldest-first; "não é seu turno" não aparece |
| **42lizard.github-tracker** (0h) | `gh` GraphQL + REST | issues/PRs autor ou assinados | — | Abrir | — | URLs/intervalo/backoff | Escopo por `viewerSubscription`; i18n en/de; cache; sem mutations |
| **lorenzo-vecchio.github** (1h) | `gh` | Repos + inbox | contagem | Abrir, **clone**, abrir no editor/agent | — | — | Foco em repos/org e fluxo de trabalho local |
| **aeron-gh.github-watch** (0h) | REST com ETag + search, pacing | Feed de PRs abertos/merged/issues | contagem | Abrir | — | alvos `owner/repo` ou `@user` | Rate-limit consciente (304 grátis, 1 request por vez) |
| **joshuagemvicente.github** (2h) | `gh` ativo | Atividade, filas, Projects, inbox | contagem + dot | Abrir, mark read/done, busca | — | backgroundRefresh off por padrão | **Multi-conta** com ícone/cor por conta e sync de identidade git |
| **tcballard.github** (2h) | Python + `gh` + `secret-tool` | Workspace maintainer (painel) | — | Review, comentar, resolver conflito, releases | — | — | Painel completo com reader de discussão/diff/review threads; confirmação explícita |

### 2.3 O que os usuários claramente valorizam nos top plugins

1. **"O que está esperando por mim?"** — reviews pedidos, PRs quebrados,
   inbox; não apenas "meus PRs".
2. **Zero configuração de token** — `gh auth login` já basta.
3. **Barra silenciosa e honesta** — cor só quando há algo acionável; opção
   "só falhas", "não acender", dot para pendências.
4. **Transições, não ruído** — notificar uma vez por mudança, nunca repetir
   após restart, não fazer flood no login, não vazar título de repo privado.
5. **Abrir rápido** — linha clicável abre exatamente o PR/issue; teclado
   completo.
6. **Confiança** — read-only por padrão, confirmação para merge/close, merge
   pinado no commit exibido, nada de token em argv/log, texto não confiável
   como plain text.
7. **Custo de API visível/controlado** — GraphQL em lote, ETag/304, backoff,
   intervalo configurável, orçamento documentado.

---

## 3. O que falta (lacunas observadas)

### 3.1 Lacunas de produto

- **Revisão de código de verdade no bar**: quase ninguém permite
  **aprovar / pedir mudanças / comentar inline** direto do painel. Só o
  `viniciusfnery.github-inbox` comenta (e `tcballard.github`, que é painel
  separado, faz review mais completo). Não há widget de bar com "approve" ou
  "request changes" em um PR.
- **Fila de review como cidadã de primeira classe**: reviews pedidos aparecem,
  mas só `docket` e `omagihu` tratam "esperando por mim" como obrigação com
  prazo/snooze. A maioria é autor-centric.
- **Multi-plataforma unificado**: GitHub domina; GitLab tem só `gitlab-ci`;
  Gitea tem só `gitearchy`; `dev-stats` cobre várias plataformas mas só
  heatmap. **Não existe um widget de PR/MR unificado GitHub + GitLab +
  Gitea/Forgejo + Bitbucket.**
- **Multi-conta**: só `omagihu` e `joshuagemvicente.github` lidam bem com
  várias contas; a maioria usa a conta ativa do `gh` e quebra/confunde ao
  trocar. Faltam cache e notificações isolados por conta (robzolkos faz
  fingerprint, mas é uma conta por host).
- **GitHub Enterprise / self-hosted**: suporte raro e experimental (robzolkos);
  muitos fixam `github.com` (inbox explicitamente não suporta GHE).
- **Merge queue / auto-merge**: nenhum enfileira merge queue nem liga
  auto-merge; só merge imediato quando limpo. `robzolkos` e `6-nine` só
  mergeiam se permitido.
- **Stacks de PR**: só `torugo.github-pr-status` agrupa stacks.
- **Gerenciar reviewers**: ninguém pede/re-pede review, remove reviewer ou
  dispensa review antigo.
- **Ciclo de vida completo do PR**: falta reabrir PR fechado, converter draft
  em ready, editar título/descrição, aplicar labels/assignees, marcar review
  comments como resolvidos, aprovar workflows pendentes.
- **Review de diff / arquivos**: nenhum bar widget mostra arquivos alterados,
  diff resumido ou conflitos com detalhe; `6-nine` mostra só linhas
  adicionadas/removidas.
- **Busca e filtros poderosos**: só alguns têm busca ao vivo (`/`); poucos têm
  filtro por org/repo, label, draft, autor, status de CI ou "meu turno".
  Nenhum tem saved views por query.
- **Fluxo local → PR**: falta "checkout deste PR", criar worktree/branch a
  partir do PR, ver status do branch local vs PR, abrir no editor/agente
  (só `omagihu`, `mulm`, `lorenzo` tangenciam).
- **Handoff para agente de IA**: só `robzolkos` (Ask agent) e `omagihu` (MCP)
  têm; não há padrão para "copiar contexto do PR/falha para o agente".
- **Resumo de atividade**: `shiplog` (merged hoje, commits, issues fechadas)
  é único e tem 1 heart; não há widget consolidado de "o que eu entreguei".
- **Modo time/equipe**: visão de carga de revisores, PRs bloqueados por time,
  revisões atrasadas de colegas — ausente.
- **Onboarding/primeiro uso**: vários exigem configurar repo/URL/arquivo à
  mão; poucos oferecem picker searchable (6-nine e gitearchy têm).

### 3.2 Lacunas técnicas / de qualidade

- **Internacionalização**: dos 8 principais, só `robzolkos` tem `i18n/` e
  apenas `en.json`. Nenhum top tem `pt-BR`, `es`, etc. O guia pede 50 locales
  com fallback; a maioria deixa strings hardcoded em inglês.
- **RTL / mirroring**: praticamente não tratado.
- **Motion**: segue o kit do Omarchy (`PopupCard`/`KeyboardPanel`) nos
  melhores, mas muitos animam com números crus ou nem seguem
  `Style.duration` / `Style.easeOut`.
- **Testes**: só 6 dos 8 repos clonados têm testes; cobertura varia de 1
  arquivo Node a suíte com mocks de `gh`, QML offscreen e contract tests.
  CI hospedado é raro.
- **Limites de recurso**: só `torugo` e `6-nine` documentam/implementam limites
  duros de stdout, tamanho de cache, paginação, tempo de resposta. A maioria
  confia no `gh` sem deadline cap.
- **Dependências**: vários exigem `jq`, `wl-copy`, `curl`, `flock`, Python,
  Go; instalações como `omagihu` precisam compilar (`make`) e rodar daemon.
  Um plugin só-QML + `gh` (ou helper enxuto) tem vantagem de instalação.
- **Segurança de notificações**: notificações do Omarchy ficam em
  `~/.local/state/omarchy/notifications/` com permissão padrão; só
  `ci-ping` se preocupa explicitamente em não nomear repo/PR privado.
- **Configuração fragmentada**: algumas opções só no `shell.json`, outras só
  in-panel; vários não expõem `schema` e ficam fora da UI de settings do
  Omarchy.
- **Search API**: quem usa REST search gasta o limite apertado de
  30 req/min; os melhores batem GraphQL em lote e usam ETag/304.
- **Estados vazios/erro**: alguns mostram tela em branco ou "conectando" sem
  explicação (omagihu critica isso no próprio README).
- **i18n de números/datas**: formatar via `Commons.I18n` / `Qt.locale` é raro.

---

## 4. Oportunidades para o plugin "PRs"

Se o objetivo é um plugin novo chamado **PRs**, os diferenciais mais claros
(ordenados por custo/benefício) são:

1. **Tudo sobre PRs em um lugar, autor + revisor**: meus PRs, reviews
   pedidos, mentions, PRs bloqueados; barra responde "tem algo meu?" com
   estados distintos (falha / running / aguardando review / pronto).
2. **Ações de merge/review de verdade** com confirmação e head pin:
   merge (métodos permitidos), close, aprovar, pedir mudanças, comentar,
   mark-read. Quase ninguém faz approve/request-changes no bar.
3. **Fila de atenção (estilo Docket)**: separar "esperando por mim" de
   "esperando por outros"; review clock / envelhecimento; snooze que volta
   quando o PR muda.
4. **Multi-plataforma** (GitHub + GitLab + Gitea/Forgejo) via `gh`/`glab`/
   `tea`, com conta ativa e cache isolado por conta.
5. **Multi-conta e GitHub Enterprise** desde o design, não como remendo.
6. **Internacionalização completa** — pelo menos `en`, `pt-BR`, `es`; usar
   `Commons.Translations` e `Commons.I18n` desde o início (diferencial raro).
7. **Stacks de PR** e agrupamento por repo/owner com ordenação por status/data.
8. **Detalhe sob demanda**: checks por nome, reviewers (aprovou / pediu
   mudanças / pendente), merge state em palavras, arquivos/linhas alteradas,
   conflitos; buscar detalhe só ao abrir o PR para não estourar timeout.
9. **Fluxo local → PR**: botão para copiar `owner/repo#123`/URL, abrir no
   agente, checkout/worktree do PR.
10. **Privacidade e segurança como feature**: nunca exibir repo/PR privado em
    notificação; texto sempre `PlainText`; URL validada; sem token em
    argv/log; limites de resposta e cache; backup/último dado bom.
11. **Instalação mínima**: só QML + helper shell/Python com `gh` e `jq`;
    sem daemon, sem compilar.
12. **Query customizável** (ex.: `is:pr is:open review-requested:@me`) e
    saved views — o `travisjeffery.gh-prs` já prova que isso é barato.

### 4.1 MVP sugerido

- `manifest.json` (`<usuario>.prs`, kind `bar-widget`, defaults + schema).
- `Service.qml` / helper: um GraphQL em lote via `gh api graphql` para
  PRs autor + review requests; REST/GraphQL para notificações e detalhes;
  polling 60–120 s com backoff e cache em `~/.cache/`.
- `BarWidget.qml`: ícone de PR + contagem + indicador de estado
  (failing/running/ready), tooltip, clique abre painel, direito atualiza.
- `Panel.qml`: seções "Precisa de mim" / "Meus PRs" / "Notificações";
  `j/k`, `Enter`, `o`, `c`, `m`, `r`, `Esc`; detalhe sob demanda; merge com
  confirmação e `--match-head-commit`.
- `i18n/en.json` + `pt-BR.json`; textos via `strings.t()`.
- Testes de modelo/helper com `gh` mockado + `omarchy plugin validate`.

---

## 5. Padrões técnicos observados (para copiar)

- **Estrutura**: `manifest.json`, QML(s) na raiz, helper em `bin/` ou script
  na raiz, `tests/`, `assets/`, `preview.png`, `README.md`, `LICENSE`.
- **Imports QML**: `QtQuick`, `Quickshell`, `Quickshell.Io`, `qs.Commons`
  (e `qs.Commons as Commons`), `qs.Ui`.
- **Bar vs painel**: `BarWidget` próprio (`WidgetButton`) ou um `Panel` com
  `KeyboardPanel`/`PopupCard`; alguns usam `Panel` como entry point do
  `barWidget` (`robzolkos`, `travisjeffery`, `vinicius`, `omagihu`).
- **Service**: `kinds: ["bar-widget", "service"]` + `Service.qml` com `Timer`
  e `Process`/`StdioCollector`; `keepLoaded: true` em alguns.
- **Settings**: `barWidget.defaults` + `schema` (boolean/integer/enum/string/
  array) → aparece na UI do Omarchy; leitura/escrita em
  `~/.config/omarchy/shell.json`; `omarchy bar set <id> <key> <value>`.
- **IPC**: `omarchy-shell <id> toggle|open|close|refresh` para integração com
  keybindings.
- **Notificações**: `notify-send` (ou helper do Omarchy), deduplicação via
  arquivo de claim em cache, somente transições.
- **API**: preferir GraphQL em lote (`statusCheckRollup` no search de PRs),
  paginação com limites, `ETag`/`If-None-Match` para 304, `X-Poll-Interval`,
  `Retry-After`, backoff progressivo.
- **Segurança**: `Text.PlainText`, validar `owner/name`, número, URL,
  `method`, `commit`; nunca shell; `--match-head-commit`; confirmação em dois
  passos para merge/close/mark-all-read; sem `--admin`.
- **Persistência**: cache privado 700/600 com fingerprint da conta; estado de
  dismiss/sort em `~/.local/state/...`; nunca token.
- **Publicação**: `omarchy plugin validate`, `omarchy agent look plugin`,
  `omarchy plugin add <repo> --enable`, README com screenshots, seção de
  segurança/API budget/remoção, licença MIT/ISC.

---

## 6. Fontes consultadas

- Marketplace: <https://plugins.omarchy.org/?text=PRs&sort=hearts>
- Catálogo: <https://plugins.omarchy.org/catalog.json>
- Stats (hearts/copies/views): <https://api.omarchyplugins.com/v1/stats>
- Código do site: `assets/js/app.js`, `shared.js`, `search.js`,
  `engagement.js` (em `plugins.omarchy.org/assets/js/`)
- Repos clonados para análise:
  `robzolkos/omarchy-github`, `pedroolivy/omarchy-ci-ping`,
  `HalmyLyseas/omarchy-github-status`, `travisjeffery/omarchy-gh-prs`,
  `viniciusfnery/omarchy-github-inbox`, `victorhsb/omarchy-github-pr-status`,
  `karamble/omarchy-omagihu`, `snuffomega/gitearchy`
- READMEs consultados dos demais plugins listados na seção 1.2.
