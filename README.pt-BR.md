# PRaias — plugin para Omarchy

[![Tests](https://github.com/machadoah/omarchy-plugin-pr-aias/actions/workflows/test.yml/badge.svg)](https://github.com/machadoah/omarchy-plugin-pr-aias/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Status: beta](https://img.shields.io/badge/status-beta-orange.svg)](https://github.com/machadoah/omarchy-plugin-pr-aias/issues)

> **Beta:** O PRaias está em desenvolvimento ativo (0.4.x). Os fluxos principais
> são cobertos por testes automatizados, mas espere bugs pontuais e mudanças
> breaking antes do 1.0. Reporte problemas em
> <https://github.com/machadoah/omarchy-plugin-pr-aias/issues>.

Seus pull requests do GitHub e merge requests do GitLab na barra do Omarchy:
PRs/MRs autorais e pedidos de revisão com status de CI/revisão, filtro
persistente por dono, modo foco e regras de ocultação, busca ao vivo, detalhe
sob demanda e ações de merge, fechar e aprovar com confirmação em dois passos.

A autenticação usa o login que você já tem no GitHub CLI (`gh`). Nenhum token é
configurado, lido, guardado ou passado em argumentos.

![Painel do PRaias](assets/panel.png)

| Detalhe e threads de review | Filtro e foco |
| --- | --- |
| ![Detalhe do PRaias](assets/detail.png) | ![Menu de filtro](assets/filter.png) |

![Thread completa do PRaias](assets/thread.png)

## O que faz

- **Widget na barra** com ícone de PR, contagem configurável (`attention`,
  `failing`, `authored`, `none`) e cor de atenção. Barra, tooltip e
  notificações seguem o filtro/modo foco/ocultos ativos.
- **Painel** com duas seções — pedidos de revisão e seus PRs abertos —
  ordenáveis por status, data de criação, atualização recente ou mais antigos,
  e agrupáveis por dono, repositório ou sem agrupamento.
- **Multi-conta e GitHub Enterprise**: configure `host` (hostname HTTPS sem
  scheme/path/porta; padrão `github.com`) e `account` (vazio = conta ativa do
  `gh` no host), ou clique no botão de conta no cabeçalho do painel para
  alternar entre todas as identidades de `gh auth status --json hosts` (mais a
  conta GitLab ativa) e persistir a escolha. Autentique hosts/contas adicionais
  com `gh auth login --hostname <host>`. Chamadas GraphQL/REST usam o host
  selecionado, ações usam `HOST/OWNER/REPO`, e links canônicos, checks,
  notificações e `open`/`copy` são validados por host. Cache, estado de eventos,
  política e undo da inbox ficam isolados por host+conta.
- **GitLab (opcional)**: defina `platform` como `gitlab` (ou alterne no seletor
  de conta do painel) com `glab auth login` configurado. Lista merge requests
  autorais e pedidos de review via `glab api`, resume o pipeline principal e
  mapeia jobs para checks nomeados no detalhe; suporta detalhe (descrição,
  branches, labels, responsáveis, revisores, sha), **merge** (fixado no `sha`,
  squash/auto-merge/remover branch opcionais), **close**, **reopen**,
  **approve**/revogar aprovação, **comment**, **edit** de título/corpo/labels/
  responsáveis/revisores, draft/ready, discussões de review (listar, responder,
  resolver/reabrir), todos pendentes como notificações da inbox (marcar lida/
  desfazer), MRs recentes mergeados/fechados, parâmetros extras de query
  (`--authored-query` / `--review-query`, ex. `labels=bug&milestone=v1`), eventos
  desktop e múltiplos hosts/contas GitLab descobertos da config do `glab`.
  Caminhos de projeto aninhados são suportados. O GitLab também lista arquivos/
  diffs do MR, suporta comentário inline de uma linha e multi-linha, pedir
  mudanças/dismiss/aprovar com comentário, detalhe e ações de issues, todos
  classificados na inbox (notificações/menções/atribuídas), Actions de
  pipelines com retry/cancel e insights/alertas de vulnerabilidade quando o
  token permite. O `glab` guarda um token por host; múltiplos hosts/contas da
  config funcionam com caches isolados, mas trocar de conta no mesmo host
  retorna uma limitação explícita. Modo demo sempre usa GitHub.
- **Actions, alertas de segurança e insights de repos**: `v` abre um cartão de
  insights sob demanda (repositórios recentes, última release/commit, filtro de
  repositórios e heatmap de contribuições de 14 dias clicável) carregado por um
  comando `extras` separado e cacheado, sem inflar o refresh normal da lista. A
  lista ganha também uma seção **Actions** com workflow runs/pipelines recentes
  (abrir URL, `A` reexecutar ou `x` cancelar após confirmação; Enter abre jobs
  com logs e rerun de falhos) e **Alertas de segurança** resumindo alertas
  abertos de Dependabot, code scanning, secret scanning e vulnerabilidades
  GitLab por severidade, com detalhe e dismiss/reopen confirmados no GitHub.
  Filtro/foco/ocultos e privacidade de repo privado são respeitados.
- **Review inline**: clique em um arquivo no detalhe (ou pressione `I` /
  **Ver alterações**) para abrir uma janela de diff com o patch e números de
  linha. Selecione uma linha (`j/k` ou clique) e pressione `Enter`/`I` (ou
  clique duas vezes) para postar comentário inline ancorado no head commit;
  selecione um intervalo com `J/K` ou `Shift+clique` para comentário
  multi-linha (`start_line`/`line`). **Dispensar review** e **Aprovar com
  comentário** têm fluxos de confirmação/compositor. A seção de revisões lista
  autor/estado/corpo de cada review.
- **Issues e ações na inbox**: issues atribuídas/mencionadas abrem um detalhe
  (corpo, etiquetas, responsáveis, state reason, comentários recentes e linha
  do tempo) com ações confirmadas de comentar, fechar/reabrir e adicionar/remover
  etiqueta/responsável usando as opções disponíveis no repo; funciona no GitHub
  e GitLab. Notificações expõem reason/tipo/idade, incluem subjects Release/
  Discussion/CheckSuite com fallback seguro, paginam até 100 itens e podem ser
  filtradas com `y` (motivo), `t` (tipo), o menu de filtro ou tokens `reason:`/
  `type:`; `U` silencia uma thread, `b` silencia todas com confirmação e o
  mesmo undo local do mark-read.
- **Relatório para agente**: no detalhe pressione `i` (ou **Relatório para
  agente**) para gerar um prompt limitado em Markdown ou JSON
  (`agentReportFormat`) com schema `omarchy-prs-agent-report/v1` e aviso
  `untrusted` e copiá-lo para o clipboard; um toast fixo confirma que foi
  copiado. (O helper também aceita `agent-report --launch` para abrir o agente
  padrão do Omarchy via `omarchy agent prompt` quando chamado explicitamente.)
  Texto do repositório é tratado como dado não confiável: HTML escapado,
  sintaxe Markdown escapada, URLs desarmadas (`hxxps://`), controle/bidi
  removidos e descrição/arquivos/checks/labels/threads limitados, sem links
  clicáveis ou instruções.
- **Servidor MCP local somente leitura (opcional)**: `bin/prs-helper
  mcp-server` fica desligado por padrão (setting `mcpEnabled` é `false`; exige
  também `--enable` ou `OMARCHY_PRS_MCP_ENABLED=1`) e token próprio
  (`--token`/`OMARCHY_PRS_MCP_TOKEN`, 16–200 chars, nunca o token gh/glab).
  Fala JSON-RPC por linha em stdio e expõe só `list_prs`, `get_pr_report`, `list_issues`, `get_actions`, `get_alerts` e `get_insights`,
  retornando payloads limitados/sanitizados como dados não confiáveis; nenhuma
  tool de escrita (merge/close/approve/comment/edit) é exposta. Exemplo:
  `OMARCHY_PRS_MCP_ENABLED=1 OMARCHY_PRS_MCP_TOKEN='seu-token-local-1234' bin/prs-helper mcp-server`.
- **Fluxo local (opcional)**: configure `localRoot` (padrão `~/Projects`) e
  `localEditor` (padrão `omarchy-launch-editor`, comando no PATH ou executável
  absoluto sem argumentos). O detalhe escaneia `localRoot` por um checkout git
  existente cujo remote `origin` bata com host/repo do PR e mostra caminho e
  estado limpo/sujo. Ações no detalhe (todas confirmadas antes): copiar
  `owner/repo#numero` (`g`), abrir o checkout local no editor (`l`), fazer
  fetch + checkout da branch do PR (`L`, recusado se o checkout estiver sujo —
  nunca reset/force), ou criar worktree em `<root>/<repo>-pr-<numero>` na branch
  `pr-<numero>` (`w`). Git e editor rodam por argv sem shell; caminhos precisam
  ficar dentro de `localRoot` e branches são validadas. Sem auto-clone: clone o
  repositório em um dos diretórios de `localRoot` uma vez.
- **Priorização tipo Docket**: separa "Aguardando sua revisão" (esperando por
  você) de "Seus pull requests (aguardando outros)", mostra `aguardando <idade>`
  e marcador `atrasado` em review requests acima de `docketDueHours` (prazo
  configurável, padrão 24h), e ordena pelo relógio de review (`clock`). `z`
  drena/snooza o PR selecionado até mudar (`updatedAt`/head SHA) e `Z` restaura
  todos os drenados da conta. O estado fica por plataforma/host/conta em
  `docket-<key>.json` e é aplicado em listas fresh/cache/stale; PRs drenados
  somem das seções, contagem da barra e notificações e voltam automaticamente
  quando mudam. Contadores de atrasados/drenados aparecem só no rodapé do
  painel, sem poluir a barra.
- **Filtro persistente por dono** (`f`): todos, `@você` ou uma organização
  presente nos PRs; salvo em `shell.json` (`filterOwner`) e aplicado
  globalmente. Os menus de filtro e configurações são overlays opacos que
  fecham ao clicar fora deles dentro do painel; cada linha tem alvo de 44px.
- **Configurações in-panel** (botão de engrenagem ou `,`): altere intervalo de
  atualização, modo do badge da barra, notificações (mestre e por tipo), filtro
  de dono e fixação do painel sem sair do painel. **Fixar painel** (`p` ou a
  linha nas configurações) mantém o painel aberto ao clicar fora; `Esc`, o
  ícone da barra, IPC ou uma ação explícita ainda fecham.
- **Acessibilidade e estados vazios refinados**: botões, linhas de filtro/
  configurações e cards de PR expõem `Accessible.role`/`Accessible.name` do
  QML; estados vazios, filtrados e de busca mostram ícone, texto centralizado
  e ações diretas **Limpar busca** / **Limpar filtro e foco**.
- **Modo foco** (`F`) e multi-dono/repo (`focusOwners`): restringe painel e
  estado global aos donos/repos escolhidos, com exclusões `!owner/repo`.
  Donos podem ser marcados com checkboxes no menu de filtro.
- **Ocultar/mutar donos ou repos** (`hidden`): oculta uma org, um repo ou mantém
  uma exceção visível (`["acme", "!acme/keep"]`) em tudo — painel, barra,
  tooltip e notificações.
- **Busca ao vivo** (`/`): filtra por título, `owner/repo`, `#número` e autor
  com múltiplos tokens; `Enter` aplica, `Esc` limpa e depois fecha.
- **Queries customizadas** (`authoredQuery`, `reviewQuery`): sobrescrevem as
  buscas padrão; precisam conter `is:pr` (ganham `archived:false` e
  `sort:updated-desc` se faltarem). Query inválida volta ao padrão com aviso.
- **Detalhe** buscado só ao abrir: descrição, branches (`head → base`),
  arquivos/linhas, estado de merge, checks por nome (falhando/rodando/passando),
  revisores, labels, responsáveis, contagem de comentários de discussão e
  inline, threads de review abertas com arquivo:linha/autor/estado/preview,
  resumo de arquivos (caminho, +/−, até 50 vindos da request) e head commit.
- **Ações confirmadas em dois passos**: abrir (`o`), copiar link (`c`), aprovar
  (`a`, só em PR de outra pessoa), **comentar** (`C`) e **pedir mudanças**
  (`R`) por um compositor inline (comentário exige texto; pedir mudanças aceita
  corpo opcional; ambos validados e limitados a 2000 chars), merge (`m`, só
  métodos permitidos pelo repositório, fixado ao head commit exibido com
  `--match-head-commit`, sem `--admin`) e fechar (`x`, opcional apagar branch
  com `d`). Ações de review só aparecem em PRs de outra pessoa. A confirmação de
  merge também oferece **auto-merge** (`t`) e **apagar branch**, e repositório
  que exige merge queue cai na fila em vez de falhar; o detalhe mostra
  auto-merge/fila.
- **Ciclo do PR**: **reabrir** PRs fechados, **marcar pronto** / **converter em
  rascunho** (depende do plano no GitHub) e editar **título** (`T`) ou
  **descrição** (`B`) com validação (título ≤256, descrição ≤2000) e compositor
  de confirmação.
- **Threads de review**: o detalhe lista threads abertas/resolvidas (limitadas
  a 50, abertas primeiro, com marca de parcial quando truncado); `j/k` ou
  clique seleciona, `s` resolve/reabre após confirmação e `y` responde por
  compositor multilinha (`Ctrl+Enter` envia, corpo obrigatório ≤2000 chars). Um
  botão de olho ao lado das ações da thread (ou `v` no detalhe) abre a thread
  completa em um overlay com o contexto de código ao redor da linha comentada e
  todos os comentários com autor, data e corpo completo (`r` atualiza,
  `s`/`y`/`o`/`c` agem, `v`/`Esc` fecham). As mutations do helper validam
  thread ID, não usam shell, são bloqueadas em demo mode e erros recarregam o
  detalhe em vez de deixar estado otimista.
- **Fechados / mergeados recentemente**: seção para PRs fechados ou mergeados
  nas últimas **72h** (janela fixa documentada abaixo; helper guarda até 20
  itens, o painel mostra até 10 mais novos) buscados com
  `is:pr is:closed involves:@me archived:false sort:updated-desc`. Respeita
  filtro por dono, foco/ocultos, busca e agrupamento; itens abrem/copiam a URL
  validada do PR. Quando mudou algo hoje, o rodapé e o tooltip da barra mostram
  um resumo curto (`Hoje: X mergeados · Y fechados`, dia no fuso local). Itens
  recentes nunca afetam badge, estado ativo ou contagens de PR na barra.
- **Etiquetas e pessoas** (`E`): gerencia labels, responsáveis e revisores
  pedidos no detalhe — adiciona pelo compositor (`Enter`), remove um item após
  confirmação (`Enter`/`Esc`); labels ≤50 chars, logins do GitHub ou
  `org/team` validados, até 20 itens por request, usando `gh pr edit
  --add/remove-label/--add/remove-assignee/--add/remove-reviewer`, com refresh
  do detalhe após cada mudança.
- **Inbox**: **notificações** não lidas do GitHub (request REST condicional com
  ETag e Last-Modified persistidos, enviando `If-None-Match`/`If-Modified-Since`;
  304 reutiliza o cache sem custo de rate limit e sem disparar eventos; erros/
  rate limit degradam sem quebrar a lista), **menções** (`mentions:@me`) e
  **issues
  atribuídas** (`is:issue assignee:@me`) em seções separadas com contadores.
  Seções ficam ocultas quando vazias, limitadas a 30 itens armazenados,
  respeitam filtro por dono, foco/ocultos, busca, ordenação e agrupamento, e
  renderizam texto do GitHub como `PlainText`; itens abrem/copiam URLs válidas
  de issue ou PR do GitHub. Notificação selecionada pode ser marcada como lida
  com `m`, ou todas as não lidas com `M`; ambas pedem confirmação antes,
  atualizam contadores e barra na hora e oferecem undo local breve (`u` ou
  clique no toast) com estado por conta. O modo demo inclui uma inbox fictícia.
- **Notificações em transições**: novo pedido de revisão, CI começando a falhar
  e PR pronto para merge. Nunca repete no restart; PR privado não expõe repo,
  número ou título.
- **Uso resiliente da API**: paginação até 300 PRs por seção, cache/estado/
  política por conta, backoff exponencial, respeito a `Retry-After`/
  `X-RateLimit-Reset`, cache stale servido durante pausa, resultado parcial em
  erro de página seguinte e orçamento visível (`API restante/limite · renova
  HH:mm`).
- **i18n e RTL**: catálogos completos em **inglês**, **português (pt-BR)** e
  **espanhol** (`es-MX` cai em `es` pelo fallback de idioma base; outros locales
  do Omarchy caem em inglês por string), com plurais via
  `Commons.I18n`/`Translations`. Números e datas usam
  `Commons.I18n.formatNumber`/`formatLocale`. Em idiomas RTL o layout espelha
  com `LayoutMirroring.enabled: Commons.I18n.rightToLeft`, e as setas de
  Voltar, branches e confirm hints são invertidas. Todo texto do GitHub/GitLab
  em `PlainText` e URLs/argumentos validados.
- **Modo demo** (setting `demoMode` ou `--demo` no helper): PRs fictícios
  cobrindo falha/rodando/passando/rascunho/privado/conflito, com todas as ações
  bloqueadas e zero chamadas ao GitHub — usado em previews e screenshots.
  Cenários demo selecionáveis (`demoScenario` ou `--demo-scenario`): `default`,
  `large-pr` (PR grande com 50 arquivos/137 no total, 12 threads e diff longo com
  Unicode), `large-inbox` (30 notificações, 15 menções, 15 atribuídas, 20
  recentes), `enterprise` (host GitHub Enterprise + múltiplas contas) e `stress`
  (60 PRs + 40 reviews + PR grande + inbox grande + Actions/alertas/insights
  completos).

## Requisitos

- Omarchy com suporte a plugins de shell (Quickshell / `qs.Ui` / `qs.Commons`).
- [GitHub CLI](https://cli.github.com) autenticado: `gh auth login` para GitHub.
- Opcional [GitLab CLI](https://gitlab.com/gitlab-org/cli) (`glab`) autenticado
  (`glab auth login`, ou `glab auth login --hostname <host>`) para GitLab;
  `glab api` precisa suportar o filtro `reviewer_username` de merge requests.
- `python3` (somente biblioteca padrão) para o helper; `git` para o fluxo
  local opcional.
- `wl-copy` (copiar link) e `xdg-open` ou `omarchy-launch-webapp` (abrir PRs),
  já incluídos no Omarchy.

## Instalação

```bash
omarchy plugin add https://github.com/machadoah/omarchy-plugin-pr-aias.git --enable
```

Ou a partir de um checkout local:

```bash
ln -s "$PWD" ~/.config/omarchy/plugins/io.github.machadoah.omarchy-plugin-pr-aias
omarchy-shell shell rescanPlugins
omarchy bar put io.github.machadoah.omarchy-plugin-pr-aias --section right
```

Atualizar:

```bash
omarchy plugin update io.github.machadoah.omarchy-plugin-pr-aias
```

## Uso

Teclado no painel:

| Tecla | Ação |
| --- | --- |
| `j` / `k`, `↑` / `↓` | mover seleção |
| `Enter` | abrir o PR selecionado |
| `o` | abrir no navegador/webapp |
| `c` | copiar o link |
| `/` | busca ao vivo por título, repo, `#número` ou autor (`Enter` aplica, `Esc` limpa/fecha) |
| `f` | abrir/fechar menu de filtro e foco |
| `,` | abrir/fechar configurações do painel |
| `p` | fixar/soltar o painel (ignora cliques fora enquanto fixado) |
| `s` | alternar ordenação: status → data → atualização → mais antigos |
| `g` | alternar agrupamento: dono → repositório → desligado |
| `y` / `t` | alternar filtro de motivo / tipo da inbox |
| `U` | silenciar/descadastrar a notificação selecionada (confirmar) |
| `v` | abrir/fechar cartão de repositórios/contribuições |
| `b` | silenciar/descadastrar todas as threads de notificação (confirmar) |
| `F` | ligar/desligar modo foco (`focusOwners`) |
| `z` | drenar/snoozar o PR selecionado até ele mudar (`updatedAt`/head) |
| `Z` | restaurar todos os PRs drenados da conta ativa |
| `r` | atualizar agora |
| `Esc` | limpar busca, fechar filtro, voltar do detalhe ou fechar o painel |

No detalhe: `j/k` seleciona uma thread de review, `o` (abrir link), `c` (copiar
link), `g` (copiar `owner/repo#numero`), `i` (Relatório para agente: copiar relatório sanitizado para o clipboard), `I` (abrir janela de diff do arquivo selecionado; depois
`Enter`/`I` comenta na linha selecionada), `l` (abrir checkout local), `L` (fazer checkout da
branch local), `w` (criar worktree), `a` (aprovar), `C`
(comentar), `R` (pedir mudanças), `T` (editar título), `B` (editar descrição),
`E` (etiquetas e pessoas), `v` (abrir thread completa em overlay), `s`
(resolver/reabrir thread selecionada), `y` (responder thread selecionada), `m` (merge), `x` (fechar PR), `d` (alternar
apagar branch na confirmação de fechar/merge), `t` (alternar auto-merge na
confirmação de merge), `←`/`→` alternam o método de merge na confirmação, `Esc`
volta. Comentar/pedir mudanças
abre um compositor (`Enter` envia, `Esc` cancela); comentário exige texto,
pedir mudanças aceita comentário opcional. Editar título usa campo de uma linha
(`Enter` envia); editar descrição usa campo multilinha (`Ctrl+Enter` envia).
Etiquetas e pessoas alterna entre Etiquetas/Responsáveis/Revisores, adiciona o
valor digitado com `Enter` e remove um item após confirmação. Botões no detalhe
também expõem reabrir (quando fechado), marcar pronto / converter em rascunho,
editar título, editar descrição e etiquetas e pessoas. Quando o repositório
exige merge queue, o merge cai na fila; auto-merge também pode ser ligado
explicitamente.

Clique direito no ícone da barra força a atualização. O menu de filtro lista os
donos, o toggle de modo foco e checkboxes para marcar donos/repos do foco.
Clique fora de qualquer menu (em qualquer lugar do painel) ou pressione `Esc`
para fechá-lo; o menu de configurações também alterna pin, notificações, badge
e intervalo de atualização.

## Configuração

Ficam no entry do widget em `~/.config/omarchy/shell.json` e aparecem em
Settings > Plugins:

| Chave | Padrão | Descrição |
| --- | --- | --- |
| `refreshIntervalSec` | `120` | Intervalo entre atualizações (30–3600 s). |
| `badge` | `attention` | Contagem da barra: `attention` (falhas + revisões + notificações não lidas), `failing`, `authored` ou `none`. |
| `countDrafts` | `false` | Incluir rascunhos na contagem da barra. |
| `showLabel` | `true` | Mostrar a contagem ao lado do ícone. |
| `notify` | `true` | Ativar notificações desktop. |
| `notifyReviewRequests` | `true` | Notificar novos pedidos de revisão. |
| `notifyFailures` | `true` | Notificar quando o CI dos seus PRs começa a falhar. |
| `notifyReady` | `true` | Notificar quando seu PR fica pronto para merge. |
| `openLinks` | `browser` | `browser` (xdg-open) ou `webapp` (omarchy-launch-webapp). |
| `maxItems` | `50` | Máximo de PRs por seção (10–300, paginado em lotes de 100). |
| `filterOwner` | `""` | Dono selecionado no filtro; vazio = todos. Atualizado pelo painel. |
| `platform` | `github` | `github` (via `gh`) ou `gitlab` (via `glab`). Atualizado pelo seletor de conta do painel. |
| `host` | `github.com` | Hostname GitHub/GitLab (HTTPS, sem scheme/path/porta), ex. `ghe.example.com` ou `gitlab.example.com`; GitLab usa `gitlab.com` por padrão. Autentique com `gh auth login --hostname <host>` ou `glab auth login --hostname <host>`. |
| `account` | `""` | Login no host selecionado; vazio usa a conta ativa do `gh`. Atualizado pelo seletor de conta/host do painel. |
| `sortBy` | `status` | `status`, `date`, `updated`, `age` ou `clock` (mais antigos primeiro). Alternar com `s`. |
| `docketDueHours` | `24` | Review requests aguardando mais que essas horas (1–720) ficam marcados como atrasados na visão Docket. |
| `groupBy` | `owner` | `owner`, `repo` ou `none`. Alternar com `g`. |
| `pinPanel` | `false` | Mantém o painel aberto ao clicar fora. Alternar com `p` ou nas configurações in-panel; Esc/barra/IPC ainda fecham. |
| `focusMode` | `false` | Restringe painel/barra/notificações a `focusOwners`. Lista vazia não altera nada. |
| `focusOwners` | `[]` | Regras de foco: `["acme", "beta/repo", "!acme/secret"]`. |
| `hidden` | `[]` | Ocultos em tudo: `["acme", "!acme/keep"]` mantém `acme/keep` visível com a org oculta; `acme/secret` oculta um repo. |
| `localRoot` | `~/Projects` | Um ou mais diretórios absolutos (ou `~/...`) separados por `:` escaneados por checkouts git correspondentes; worktrees de PR são criados no primeiro diretório. Symlinks e `..` são rejeitados. Ex.: `~/Projects:~/Courses`. |
| `localEditor` | `omarchy-launch-editor` | Comando de editor/agente executado com o caminho do checkout como único argumento (sem shell, sem argumentos). Use comando no PATH ou executável absoluto. |
| `agentReportFormat` | `markdown` | Formato copiado por **Relatório para agente**: `markdown` ou `json`. Relatórios são limitados e sanitizados como dados não confiáveis. |
| `mcpEnabled` | `false` | Switch documentado do servidor MCP local somente leitura; o servidor também exige `--enable`/`OMARCHY_PRS_MCP_ENABLED=1` e token local próprio. |
| `demoMode` | `false` | Dados fictícios embutidos e ações bloqueadas (zero chamadas ao GitHub). |
| `authoredQuery` | `""` | Busca customizada do GitHub para PRs autorais. Precisa de `is:pr`; inválida cai no padrão com aviso. |
| `reviewQuery` | `""` | Idem para pedidos de revisão (`review-requested:@me` por padrão). |

Exemplos:

```bash
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias hidden '["acme", "!acme/keep"]' --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias focusMode true --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias focusOwners '["acme", "beta/repo"]' --json
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias authoredQuery "is:pr is:open author:@me label:bug" --json
```

## Modo demo

Ative `demoMode` (`true`) ou chame o helper com `--demo` / `OMARCHY_PRS_DEMO=1`
para usar PRs fictícios determinísticos sem tocar no GitHub: múltiplos donos,
PRs falhando/rodando/passando/sem checks, rascunho, conflito e pedidos de
revisão privados. Toda ação (`merge`, `close`, `approve`, `open`, `copy`) é
recusada no modo demo e nenhum cache, estado ou chamada ao `gh` é feito.

```bash
omarchy bar set io.github.machadoah.omarchy-plugin-pr-aias demoMode true --json
bin/prs-helper list --demo --limit 50
bin/prs-helper list --demo --demo-scenario stress --limit 50
bin/prs-helper detail --demo --demo-scenario large-pr --repo acme/web --number 107
bin/prs-helper list --demo --demo-scenario enterprise --limit 10
```

No painel, o modo demo adiciona a linha **Cenário demo** nas configurações
in-panel (`demoScenario`) para trocar os cenários ao vivo.

## Como funciona

Tudo passa por `bin/prs-helper` (Python 3, stdlib), que chama `gh` por argv sem
shell:

- `list`: uma consulta GraphQL em lote busca PRs autorais, pedidos de revisão,
  menções, issues atribuídas e PRs recentes fechados/mergeados (com rollup de
  checks do último commit nos PRs);
  pagina em lotes de 100 até o limite configurado, deduplicando por
  `repo#number`. Erro de página seguinte retorna resultado parcial sem atualizar
  cache, estado de eventos ou notificações. Flags de query customizada são
  validadas e entram na chave do cache. Notificações não lidas são buscadas com
  `gh api --include notifications?all=false&per_page=50` usando validadores
  `If-None-Match` (ETag) e `If-Modified-Since` (Last-Modified) armazenados por
  conta (304 reutiliza o cache, sem custo de rate limit e sem disparar eventos;
  payloads são validados, só assuntos issue/PR são mantidos e flags de privado
  preservadas), limitadas a 30 itens por seção. PRs recentes fechados/mergeados
  são limitados a 20 entradas guardadas (o painel aplica a janela de 72h / 10
  mais novos).
- `detail`: descrição, revisores, checks individuais, labels, responsáveis,
  resumo de arquivos (limitado a 50 entradas das primeiras 100), contagens de
  comentários de discussão/inline, threads de review (até 50 de 100 com
  contagem de abertas e flag de parcial), refs de revisores pedidos e métodos
  de merge do repositório, buscados só ao abrir o PR.
- `merge` / `close` / `approve` / `comment` / `request-changes` / `reopen` /
  `ready` / `edit`: validados, com confirmação em dois passos, sem shell; merge
  fixado com `--match-head-commit`, com `--auto`/`--delete-branch` e retry sem
  método quando o GitHub exige merge queue; `edit` também gerencia labels,
  responsáveis e revisores com validação de label/login e limites de itens.
- `resolve-thread` / `unresolve-thread` / `reply-thread`: mutations GraphQL
  com thread ID validado e limites de corpo de resposta (≤2000 chars,
  obrigatório).
- `thread-detail --repo --number --thread-id`: retorna a thread completa
  (metadados, até 50 comentários de ≤2000 chars e hunk de contexto ao redor da
  linha) para o overlay de thread completa no GitHub e GitLab.
- `mark-read --thread-id ID --confirm` / `mark-all-read --confirm`:
  `PATCH /notifications/threads/{id}` / `PUT /notifications`, nunca sem
  confirmação; `undo-read --thread-id ID|all` só restaura localmente pelo
  snapshot de undo por conta (sem mutation no GitHub).
- `docket-drain --repo --number --updated-at --head-sha` /
  `docket-undrain --all|--repo --number`: estado de snooze por conta; `list`
  filtra PRs correspondentes e remove a entrada quando `updatedAt` ou
  `headSha` mudam.
- `open` / `copy`: abrem/copiam apenas URLs validadas contra o host e
  plataforma selecionados (`https://<host>/.../pull/...`,
  `.../-/merge_requests/...`, `.../-/issues/...`).
- `copy-ref`: copia `owner/repo#numero` (repo/número validados).
- `agent-report --repo --number --format markdown|json [--copy]`: relatório
  limitado e sanitizado como dado não confiável; `--copy` copia via `wl-copy`.
- `mcp-server --enable --token TOKEN` (`--host`/`--account`/`--platform`):
  servidor MCP stdio somente leitura opcional; desligado a menos que habilitado
  explicitamente e com token local próprio validado; expõe só `list_prs` e
  `get_pr_report` com payloads sanitizados/limitados.
- `local-open --path --local-root --editor --confirm` /
  `local-checkout --repo --number --branch --mode checkout|worktree
  --local-root --editor --confirm`: validam confirmação, root local, branch,
  contenção de path e comando editor; detectam checkout por `.git/config`; rodam
  `git fetch`/`git checkout` ou `git worktree add -b pr-N` sem shell e sem
  force/reset; recusam checkout sujo no checkout de branch; abrem o editor com
  o diretório como único argumento.
- `--platform github|gitlab` (padrão `github`) e `--host HOST` /
  `--account LOGIN`: todo comando aceita essas flags de identidade (padrão
  `github.com` ou `gitlab.com`, conta ativa). GraphQL/REST do GitHub recebem
  `--hostname HOST`; ações usam `--repo HOST/OWNER/REPO` (omitido em
  github.com para manter o argv existente); selecionar conta não ativa de um
  host roda `gh auth switch --hostname HOST --user LOGIN` antes. GitLab roda
  `glab api` com `GITLAB_HOST=HOST`; `user` identifica a conta ativa,
  `merge_requests` lista MRs autorais/reviewer, `projects/<encoded>/
  merge_requests/<iid>` + `/jobs` do pipeline alimentam detalhe/checks, e
  merge/close/reopen/approve/comment usam os endpoints REST do GitLab.

Cache, estado de eventos, undo da inbox e política de backoff ficam em
`~/.cache/omarchy-prs/` (diretório `700`, arquivos `600`) separados por host e
conta do `gh` (`cache-<login>.json`, `state-<login>.json`, `policy-<login>.json`,
`inbox-<login>.json` em github.com; `cache-<host>_<login>.json` e arquivos
`state-`/`policy-`/`inbox-` equivalentes em hosts Enterprise;
`cache-gitlab_<host>_<login>.json` e `policy-gitlab_<host>_<login>.json` para
GitLab; PRs drenados ficam em `docket-<key>.json` usando a mesma chave por
conta, inclusive `docket-gitlab_<host>_<login>.json`). A lista de contas
vem de `gh auth status --json hosts`; nenhum token é lido ou salvo. Um cache
curto evita requisições duplicadas entre monitores. Eventos saem só na
requisição que avança o estado, então notificações não repetem.

**Limitações:** `host` deve ser um hostname (HTTPS é sempre usado; scheme,
path e porta são rejeitados). O `gh` guarda uma conta ativa por host, então
trocar entre contas do mesmo host altera a conta ativa global do `gh`
(`gh auth switch`); hosts diferentes ficam independentes. Notificações aceitam
assuntos issue/PR; assuntos não suportados são descartados do payload. O fluxo local exige o repositório já clonado em um dos diretórios de `localRoot` (sem
auto-clone; checkouts symlink são ignorados; worktrees ficam no primeiro
diretório) e o editor não aceita argumentos.
GitLab usa um token `glab` por host configurado e descobre hosts/contas extras
da config do `glab`; a troca usa arquivos de cache/estado isolados. São
suportados MRs autorais, review requests, checks de pipeline/jobs, merge/close/
reopen/approve/unapprove/comment, edições de título/corpo/label/responsável/
revisor, draft/ready, discussões de review, todos pendentes e MRs recentes
mergeados/fechados; pedir mudanças, comentário inline e dismiss-review seguem
só no GitHub. Modo demo sempre usa `github.com`.

Falhas e rate limit usam backoff progressivo (1m → 2m → 4m… teto 15m) e leem
`Retry-After`/`X-RateLimit-Reset` do `gh api --include` mais o campo `rateLimit`
do GraphQL. Enquanto pausado, o último cache é servido como stale com contagem
regressiva e sem novas chamadas. O rodapé mostra o orçamento da API
(`API restante/limite · renova HH:mm`).

## Desenvolvimento

```bash
omarchy plugin validate .
./tests/run.sh
omarchy agent look plugin .
omarchy-shell shell reloadPlugins
```

A suíte tem 92 testes unitários/de integração: contrato do helper com
`gh`/`glab` falsos no `PATH`, modelo puro em Node e checagens estáticas de
fontes/i18n/manifest. Também roda um teste QML offscreen do Quickshell
(`tests/qml`, 176 checks) que exercita a `PanelKeyCatcher` real com dados demo —
sem chamadas reais de API — cobrindo lista/filtro/configurações/pin, detalhe/
review/ciclo, janela de diff/compositores inline/dismiss/approve, overlay de
thread completa, detalhe/ações de issue, filtros/undo da inbox,
actions/alerts/insights, docket e invariantes de layout/acessibilidade. O CI
roda o mesmo `./tests/run.sh` no GitHub Actions.

```text
manifest.json          id io.github.machadoah.omarchy-plugin-pr-aias, schema e defaults
BarWidget.qml          entrada da barra (BarIconButton) e loader do painel
Panel.qml              estado do painel, busca/filtro/foco, detalhe, confirmações, notificações
Model.js               lógica pura (parsing, sort, grupos, filtros/regras, merge rules)
bin/prs-helper         helper Python (gh, paginação, backoff, cache, eventos, demo)
i18n/                  en.json, pt-BR.json e es.json
assets/                screenshots de painel/detalhe/filtro/thread
tests/                 test_helper.py, test_sources.py, model.test.js, run.sh
tests/qml/             fluxo de teclado offscreen do Panel.qml (shell.qml, stub KeyboardPanel)
CHANGELOG.md           notas de release
README.md              README em inglês
```

## Remoção

```bash
omarchy plugin remove io.github.machadoah.omarchy-plugin-pr-aias
rm -rf ~/.cache/omarchy-prs
```

## Licença

MIT. Veja [LICENSE](LICENSE).
