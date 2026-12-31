# CHALLENGE — onde o PRs ainda perde

Análise comparativa do plugin **PRs** (`io.github.machadoah.omarchy-plugin-pr-aias`) contra os
plugins destacados do marketplace e do ecossistema GitHub/PR do Omarchy.
Complementa o [CONTEXT.md](CONTEXT.md), que levanta o mercado; aqui o recorte é
competitivo e acionável.

- **Data do levantamento:** 29/12/2026
- **Fontes:** `CONTEXT.md`, `plugins.omarchy.org/catalog.json`, API de
  engajamento (`hearts` / `copies` / `views`), READMEs e código dos plugins
  citados.
- **Números** (hearts/copies/stars) mudam com o tempo; são um retrato da data
  acima.

---

## 1. O que o nosso PRs já entrega

Para calibrar a comparação, o que já está implementado e testado:

- **Barra** com ícone de PR, contagem configurável (`attention`, `failing`,
  `authored`, `none`) e cor de atenção.
- **Painel** com seções “Aguardando sua revisão” e “Seus pull requests”,
  ordenação por status ou data.
- **Filtro persistente por dono** (`filterOwner` em `shell.json`): todos,
  `@usuario` ou organizações presentes nos PRs. O filtro é estado global:
  barra, contagem, tooltip e notificações olham só o dono selecionado.
- **Detalhe sob demanda**: descrição, branches, arquivos/linhas, estado de
  merge, checks por nome (falhando/rodando/passando), revisores, labels, head
  commit.
- **Ações confirmadas em dois passos**: abrir, copiar link, aprovar (em PR de
  outra pessoa), merge usando só métodos permitidos pelo repositório e fixado
  ao head commit (`--match-head-commit`, sem `--admin`), fechar com opção de
  apagar branch.
- **Notificações em transições**: novo review request, CI que começa a falhar,
  PR que fica pronto para merge; não repete no restart; PR privado não expõe
  repositório, número ou título.
- **Autenticação via `gh` CLI**, sem token próprio; helper Python (stdlib),
  cache local privado (`~/.cache/omarchy-prs/`, 700/600), eventos deduplicados
  entre monitores.
- **i18n** en + pt-BR + es com RTL, textos sempre em `PlainText`, validação de
  URL/args.
- **Testes**: 72 testes (37 helper, 28 modelo em Node, 7 fontes estáticas)
  mais fluxo QML offscreen (38 checks) e `omarchy plugin validate`.

O que isso significa: contra os concorrentes diretos pequenos de PR, já estamos
maduros. A distância aparece contra os **superapps de GitHub/inbox** e contra
recortes especializados dos líderes.

---

## 2. Claramente na nossa frente (nível 1)

| Plugin | Tração (29/12/2026) | Por que está na frente | O que falta para encostar |
|---|---|---|---|
| **`robzolkos.github`** | 61h · 1.215 copies · 69★ | Superapp de GitHub: notificações não lidas com mark-read e mark-all confirmado, review requests, PRs autorais com checks, issues atribuídas, Actions ativas e falhas com dismiss, repositórios com métricas/filtros, calendário de contribuições, busca, Ask agent, i18n, cache por fingerprint de conta, preflight de rate limit, paginação completa, Enterprise experimental e suíte grande de testes. | Inbox/notificações e issues; Actions; dashboard de repos/contribuições; Ask agent; paginação/rate-limit/Enterprise. |
| **`karamble.omagihu`** | 5h · 13 copies · 2★ | Radar developer-centric com daemon Go, multi-conta + Enterprise, disciplina de rate limit, risco local (unpushed, rebase/merge interrompidos, divergência de base), MCP para agentes, alertas “wake me when” com prazo e kill switch. | Multi-conta, daemon/estado local, MCP/handoff, alertas com prazo, Enterprise. |
| **`halmylyseas.github-status`** | 4h · 56 copies · 2★ (verified) | Dashboard mais amplo: inbox de notificações com reason/idade, PRs autorais com CI/review, review requests, issues autorais com filtro de subscribed, repositórios com última release/commit, busca ao vivo, seções dobráveis, último comentarista no hover, degradação graciosa, custo de API documentado e testes QML/contract/CI. | Notificações/issues/repos, busca, estados de erro ricos, testes QML e CI. |
| **`viniciusfnery.github-inbox`** | 2h · 11 copies · 2★ | Inbox completa: mentions com read-state local, recently closed, **preview** de PR/issue com descrição/comentários, **comentar** e **merge** no preview (confirmado e pinado), fuzzy find, focus mode com org/repo ocultos, notificações por notificação/mention, undo dismiss e IPC (`toggle/open/find/focus/settings`). | Mentions/recently closed, preview rico com comentários, comentar, busca fuzzy, ocultar/mutar org/repo, undo e IPC de navegação. |

---

## 3. Na nossa frente em recortes específicos (nível 2)

| Plugin | Onde ganha de nós | Onde já ganhamos dele |
|---|---|---|
| **`travisjeffery.gh-prs`** (3h · 22c · verified) | Query customizável (`is:pr review-requested:@me` etc.), agrupamento por owner, demo mode para screenshots, status verified no marketplace. | Review requests, filtro persistente com estado global, notificações, aprovar, i18n pt-BR. |
| **`torugo.github-pr-status`** (2h · 19c · verified) | Agrupamento de **stacks** de PR, barra proporcional de checks, contadores separados de discussion vs inline, limites duros de cache/timeout/paginação, backoff e lock entre monitores, testes QML offscreen. | Ações (merge/close/approve), filtro por dono, notificações, detalhe mais direto. |
| **`io.github.jeremylongshore.docket`** (1h · 4c) | Fila de obrigações: lanes review/bloqueado/pronto, ordenação oldest-first, **review clock** com overdue, drain/snooze que volta quando o PR muda, GraphQL limitado a cada 15 min. | Ações de merge/fechar/aprovar, detalhe, filtro, notificações e i18n. |
| **`io.github.pedroolivy.ci-ping`** (13h · 13c) | Três pings de CI (running/passed/failed), privacidade explícita de repo privado na notificação, merged nas últimas 24h, pin do painel, nunca repete entre monitores/restart. | Detalhe completo do PR, ações confirmadas, filtro persistente, sort e i18n. |
| **`tcballard.github`** (2h · 21c · panel) | Workspace de maintainer em painel: ler threads, revisar mudanças, resolver conflitos, releases, formulários e busca; review de verdade. | Barra leve, filtro + estado global, notificações, ações rápidas de merge/fechar/aprovar. |
| **`io.github.snuffomega.gitearchy`** (2h · 7c) | Gitea self-hosted (>= 1.19), picker/mute de repos, seções Attention/Running/Completed/My PRs/Review, “blocked by” honesto, notificações silenciosas, testes de coletor/jq/plain-text. | Só perde onde é Gitea; em GitHub não cobre. |
| **`joshuagemvicente.github`** (2h · 28c) | Multi-conta com ícone/cor por conta, sync de identidade git, Projects/queues/activity, mark read/done. | Ações de PR, filtro persistente, foco em pull requests. |
| **`lorenzo-vecchio.github`** / **`mulm.github`** | Fluxo local: clone, abrir no editor/agente, repos locais + remotos, unpushed/CI. | Review requests, filtro, ações confirmadas, notificações. |
| **`pl0xuee.pingarchy`** / **`io.github.bselleslagh.gh-actions`** / **`io.github.matiacone.omarci`** | Notificações mais amplas (security alerts, sponsors, approvals) e Actions com logs/retry/cancel. | Foco em PR e merge/fechar/aprovar; Actions ficam em plugins próprios. |
| **`io.github.edgarsilva.gitlab-ci`** (6h · 33c) | GitLab MRs + CI, notificações de pipeline/review/approval/mention e descoberta de projetos. | Só GitHub por enquanto. |
| **`io.github.qempexe.dev-stats`** (26h · 253c) | Heatmap multi-plataforma (GitHub/GitLab/Gitea/Forgejo) e uso de logins existentes. | Não é comparável em PR/ações; é estatística. |
| **`jankeesvw.github-build-monitor`** (5h · 12★) | Monitor de build da `main` agrupado por commit, migrations e dedupe de notificação entre monitores. | Foco em PR e ações; build monitor é outro recorte. |

---

## 4. Onde já estamos à frente

- **`io.github.6-nine.github-prs`**: um repositório só, sem review requests,
  filtro, notificações ou i18n; nós cobrimos mais fluxo.
- **`42lizard.github-tracker`**, **`aeron-gh.github-watch`**,
  **`ghrepo.tracker`**, **`lorenzo-vecchio.github`**: são leitura/feed/tracker;
  perdemos talvez em algum recorte (ex.: watch de pessoas/repos), mas ganhamos
  em ações, filtro global, notificações e detalhe.
- Contra **`travisjeffery.gh-prs`** e **`torugo.github-pr-status`** ganhamos em
  ações confirmadas (aprovar/merge/fechar), filtro persistente com estado
  global e notificações; falta fechar os recortes deles (query, stacks, limites,
  demo mode) para ficarmos à frente no conjunto.

---

## 5. Lacunas transversais (o que falta de verdade)

Resumindo os gaps que aparecem em vários concorrentes:

1. **Amplitude de inbox**: notificações não lidas, mentions, issues atribuídas,
   recently closed, Actions/security alerts, merged recentes.
2. **Review de verdade**: request changes, comentar, comentário inline,
   diff/arquivos por review thread, resolver thread, dismiss review.
3. **Ciclo completo do PR**: merge queue / auto-merge, apagar branch no merge,
   reabrir PR, draft → ready, editar título/body, labels/assignees/reviewers.
4. **Priorização/fila**: review clock, overdue, snooze/drain que volta quando o
   PR muda (modelo Docket), lanes por “meu turno”.
5. **Busca e organização**: busca/fuzzy dentro do painel, focus mode
   multi-repo/org, ocultar/mutar, agrupamento por owner/repo, stacks, query
   customizável, visão de time.
6. **Robustez de API**: backoff/retry, `Retry-After`, `X-Poll-Interval`, ETag/304,
   paginação além de 100, cache por fingerprint de conta, orçamento visível.
7. **Multi-conta / Enterprise / multi-plataforma**: conta ativa apenas hoje;
   GitHub.com fixo; sem GitLab/Gitea/Forgejo.
8. **Local + agentes**: worktree/checkout do PR, estado do branch local, abrir
   no editor/agente, Ask agent/MCP.
9. **Distribuição e qualidade**: README em inglês, screenshots do painel/detalhe,
   demo mode, CI no GitHub Actions, testes QML de UI/teclado, i18n além de
   en/pt-BR, RTL, release/CHANGELOG.
10. **Detalhes de UI**: resolvido no P2.7 — dropdown fecha ao clicar fora,
    linhas com 44px, settings in-panel, pin, acessibilidade QML e estados
    vazios refinados.

---

## 6. Roadmap sugerido para virar o jogo

### P0 — encostar nos líderes sem virar outro produto
1. **Robustez de API**: backoff progressivo, leitura de rate-limit/`Retry-After`,
   ETag/304, paginação até o limite configurado, fingerprint de conta no cache.
2. **Busca/filtro nível líder**: busca ao vivo, focus mode com múltiplos
   owners/repos, ocultar/mutar e query customizável; agrupamento por owner.
3. **Release de qualidade**: README em inglês, screenshots do painel/detalhe,
   demo mode, CI (`tests/run.sh`) e `omarchy plugin validate` automáticos.

### P1 — review e ciclo do PR
4. **Review inline leve**: pedir mudanças/comentar (API `gh pr review`), lista
   de arquivos/diff resumido e contadores de comentários; depois threads.
5. **Ciclo completo**: merge queue/auto-merge quando o repo exigir, deletar
   branch no merge, reabrir, draft → ready, gerenciar reviewers/labels.
6. **Inbox mínima**: notificações não lidas + mentions + issues atribuídas +
   merged/closed recentes, com mark-read opcional.

### P2 — paridade estrutural
7. **Multi-conta + GitHub Enterprise** (host configurável, cache por conta).
8. **Outras plataformas** (GitLab primeiro, via `glab`).
9. **Priorização/fila** (modelo Docket: review clock, snooze/drain).
10. **Local/agentes**: checkout/worktree do PR, abrir no editor/agente,
    relatório para agente (e MCP depois, se fizer sentido).
11. **Qualidade e i18n**: release/tags, CHANGELOG, ampliar i18n e tratar RTL.

---

## 7. Critério de “estamos à frente”

Não é ter mais features que todo mundo; é fechar os eixos em que os líderes
ganham hoje:

- **Confiabilidade**: não estourar rate limit, não repetir notificação, não
  perder dado em erro/offline, paginar de verdade.
- **Cobertura do dia a dia**: inbox + PRs + review + ações no mesmo lugar.
- **Velocidade de uso**: teclado, busca, filtro persistente e estado global
  coerente (já começamos por aqui).
- **Confiança**: read-only por padrão, ações em dois passos, head pin, sem token,
  texto sempre plain, privacidade em notificação.
- **Entrega**: README claro, preview real, CI, release e CHANGELOG.

Quando os itens P0 + P1 estiverem prontos, o PRs deixa de ser “um widget de PR
muito bom” e passa a disputar diretamente com `robzolkos.github`,
`github-status` e `github-inbox` pelo uso diário.
