# PRs — Omarchy plugin

Pull requests do GitHub direto na barra do Omarchy: seus PRs e pedidos de revisão
com status de CI, filtro persistente por dono do repositório, detalhe sob
demanda e ações de merge, fechar e aprovar com confirmação.

Usa apenas o login que você já tem no GitHub CLI (`gh`). Nenhum token é
configurado, lido ou guardado pelo plugin.

## O que faz

- **Barra** com ícone de PR, contagem e cor de atenção (falhas/pedidos de
  revisão). O resumo da barra segue o filtro ativo.
- **Painel** com duas seções: pedidos de revisão e seus PRs abertos, ordenados
  por status ou data.
- **Filtro por dono** (`f`): todos, `@seu-usuario` e as organizações presentes
  nos PRs. Persistente em `shell.json` (`filterOwner`); barra, tooltip e
  notificações olham apenas o filtro selecionado.
- **Detalhe** sob demanda: descrição, branches, arquivos/linhas modificadas,
  estado de merge, checks (falhando/rodando/passando), revisões e head commit.
- **Ações com confirmação em dois passos**:
  - enviar em outro navegador/janela webapp (`o`);
  - copiar link (`c`);
  - aprovar (`a`), somente em PRs de outra pessoa;
  - merge (`m`), usando apenas métodos permitidos pelo repositório e fixado ao
    head commit exibido (`--match-head-commit`), sem `--admin`;
  - fechar (`x`), opcionalmente apagando a branch (`d`).
- **Notificações desktop** só em transições: novo pedido de revisão, CI que
  começou a falhar e PR que ficou pronto para merge. Nunca repetem no restart;
  PRs privados não expõem repositório, número ou título na notificação.
- **Estados explícitos** para `gh` ausente, não autenticado, rate limit, timeout
  e erro de API, mantendo o último dado bom visível.
- **i18n** em inglês e português (pt-BR), seguindo o idioma do Omarchy.
- **Segurança**: texto do GitHub sempre em `PlainText`, URLs validadas
  (`https://github.com/...`), argumentos validados antes de chamar `gh`, nada
  de shell interpolation.

## Requisitos

- Omarchy com suporte a plugins de shell (Quickshell / `qs.Ui` / `qs.Commons`).
- [GitHub CLI](https://cli.github.com) autenticado: `gh auth login`.
- `python3` (somente biblioteca padrão) para o helper.
- `wl-copy` (para copiar link) e `xdg-open` ou `omarchy-launch-webapp` (para
  abrir PRs), já incluídos no Omarchy.

## Instalação

```bash
omarchy plugin add https://github.com/machadoah/omarchy-plugin-pr-aias.git --enable
```

Ou, a partir de um checkout local:

```bash
ln -s "$PWD" ~/.config/omarchy/plugins/io.github.machadoah.prs
omarchy-shell shell rescanPlugins
omarchy bar put io.github.machadoah.prs --section right
```

Para atualizar:

```bash
omarchy plugin update io.github.machadoah.prs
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
| `f` | abrir/fechar filtro por dono |
| `s` | alternar ordenação (status → data → atualização → mais antigos) |
| `g` | alternar agrupamento (dono → repositório → desligado) |
| `F` | ligar/desligar modo foco (multi-dono/repo definido em `focusOwners`) |
| `r` | atualizar agora |
| `Esc` | limpar busca, fechar filtro, voltar do detalhe ou fechar o painel |

No detalhe: `o`, `c`, `a` (aprovar), `m` (merge), `x` (fechar PR), `d` (apagar
branch na confirmação de fechar), `←`/`→` alternam o método de merge na
confirmação, `Esc` volta.

Clique com o botão direito no ícone da barra força uma atualização.

## Configuração

Opções no entry do widget em `~/.config/omarchy/shell.json` (também aparecem em
Settings > Plugins):

| Chave | Padrão | Descrição |
| --- | --- | --- |
| `refreshIntervalSec` | `120` | Intervalo entre atualizações (30–3600 s). |
| `badge` | `attention` | O que a contagem da barra mostra: `attention` (falhas + revisões), `failing`, `authored` ou `none`. |
| `countDrafts` | `false` | Incluir rascunhos na contagem da barra. |
| `showLabel` | `true` | Mostrar a contagem ao lado do ícone. |
| `notify` | `true` | Notificações desktop em transições. |
| `notifyReviewRequests` | `true` | Notificar novos pedidos de revisão. |
| `notifyFailures` | `true` | Notificar quando o CI do seu PR começa a falhar. |
| `notifyReady` | `true` | Notificar quando seu PR fica pronto para merge. |
| `openLinks` | `browser` | `browser` (xdg-open) ou `webapp` (omarchy-launch-webapp). |
| `maxItems` | `50` | Máximo de PRs buscados por seção (10–300, paginado em lotes de 100). |
| `filterOwner` | `""` | Dono selecionado no filtro; vazio = todos. Atualizado pelo painel. |
| `sortBy` | `status` | Ordenação do painel: `status`, `date` (criação mais recente), `updated` ou `age` (mais antigos primeiro). |
| `groupBy` | `owner` | Agrupar linhas por `owner`, `repo` ou `none` (desligado). |
| `focusMode` | `false` | Modo foco: restringe painel, barra, tooltip e notificações aos itens de `focusOwners`. Lista vazia não altera nada. |
| `focusOwners` | `[]` | Donos/repos do modo foco: `["acme", "beta/repo", "!acme/secret"]` (positivos exigem match; `!` exclui). Pode ser marcado no menu de filtro (linhas de dono) ou via `omarchy bar set ... --json`. |
| `hidden` | `[]` | Donos/repos ocultos em tudo: `["acme", "!acme/keep"]` oculta a org exceto `acme/keep`; `acme/secret` oculta um repo explícito. |
| `authoredQuery` | `""` | Query de busca do GitHub para seus PRs abertos. Vazio usa o padrão; precisa conter `is:pr` (ganha `archived:false` e `sort:updated-desc` se faltarem). Query inválida cai no padrão com aviso. |
| `reviewQuery` | `""` | Idem para pedidos de revisão (`review-requested:@me` por padrão). |

## Como funciona

Tudo passa por `bin/prs-helper` (Python 3, stdlib), que chama `gh` por
subprocesso sem shell:

- `list`: uma consulta GraphQL em lote busca seus PRs abertos e pedidos de
  revisão, com rollup de checks do último commit; pagina em lotes de 100 até o
  limite configurado, com resultados parciais em erro de página. Aceita
  `--authored-query`/`--review-query` (settings `authoredQuery`/`reviewQuery`);
  queries inválidas voltam ao padrão com aviso e entram na chave do cache.
- `detail`: busca descrição, revisores, checks individuais, labels e métodos de
  merge permitidos do repositório.
- `merge` / `close` / `approve`: ações validadas, só após confirmação.
- `open` / `copy`: abrem ou copiam URLs `https://github.com/...` validadas.

Cache e estado ficam em `~/.cache/omarchy-prs/` (diretório `700`, arquivos
`600`), separados por conta ativa do `gh` (cache, estado de eventos e política
de backoff por login); nenhum token é lido ou salvo. O cache recente evita
requisições duplicadas em múltiplos monitores. O helper devolve eventos de
transição apenas na requisição que atualizou o estado, então notificações não
se repetem.

Falhas e rate limit usam backoff progressivo (1m → 2m → 4m… teto 15m) e leem
`Retry-After`/`X-RateLimit-Reset` do `gh`; enquanto pausado o painel serve o
último cache como stale e mostra a contagem regressiva, sem novas chamadas. O
rodapé mostra o orçamento da API (`API restante/limite · reset`).

## Desenvolvimento

```bash
omarchy plugin validate .
./tests/run.sh
omarchy agent look plugin .
omarchy-shell shell reloadPlugins
```

Estrutura:

```
manifest.json          id io.github.machadoah.prs, schema e defaults
BarWidget.qml          entrada da barra (BarIconButton) e loader do painel
Panel.qml              painel, estado, filtro, detalhe, confirmações e notificações
Model.js               lógica pura (parsing, ordenação, filtro, merge rules)
bin/prs-helper         helper Python (gh, cache, estado, eventos)
i18n/                  en.json e pt-BR.json
tests/                 test_helper.py, test_sources.py, model.test.js, run.sh
CONTEXT.md             levantamento do marketplace de plugins
```

## Remoção

```bash
omarchy plugin remove io.github.machadoah.prs
rm -rf ~/.cache/omarchy-prs
```

## Licença

MIT. Veja [LICENSE](LICENSE).
