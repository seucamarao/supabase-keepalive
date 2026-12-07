# supabase-keepalive

Impede que projetos Supabase no plano Free sejam pausados por inatividade.
Um workflow só, a cada 2 horas, faz 3 gravações em cada projeto da lista.

Este repositório não tem código de aplicativo nem dados. Os endereços e as
chaves dos projetos ficam em *secrets* e não aparecem no log.

## Por que é público

GitHub Actions em repositório público não consome a cota de minutos da conta.
O keep-alive morava em cada repositório privado; quando a cota acabava no fim
do mês, todos paravam juntos por vários dias e os bancos eram pausados.

## Como funciona

Cada banco tem uma tabela `public.keep_alive` (trancada por RLS, sem policy) e
uma função `public.keepalive_ping()` que grava uma linha e apaga as de mais de
2 dias. O workflow chama essa função com a chave anon. Ler não basta: o
Supabase só conta escrita real.

## Incluir um projeto

O caminho curto: abrir o Claude Code na pasta do projeto e colar o texto de
[PROMPT.md](PROMPT.md). À mão, são estes passos:

1. No banco do projeto, aplicar a migration com a tabela e a função (SQL abaixo).
2. Neste repo, criar dois secrets, trocando `NOME` por um apelido em maiúsculas:
   `SUPABASE_URL_NOME` e `SUPABASE_ANON_KEY_NOME` (chave anon/publishable —
   nunca a `service_role`). O script faz isso lendo o arquivo de ambiente do
   projeto, sem mostrar os valores:
   `./cadastrar-projeto.sh NOME "/caminho/da/pasta/do/projeto"`
3. Acrescentar `NOME` na lista `projeto` de `.github/workflows/keepalive.yml`.
4. Disparar o workflow à mão e conferir as 3 linhas `✓ NOME #N HTTP 200`.
5. Apagar o workflow de keep-alive antigo do repositório do projeto, se houver.

```sql
create table if not exists public.keep_alive (
  id        bigint generated always as identity primary key,
  pinged_at timestamptz not null default now(),
  source    text not null default 'keepalive'
);
create index if not exists idx_keep_alive_pinged_at on public.keep_alive (pinged_at);
alter table public.keep_alive enable row level security;  -- sem policy = trancada

create or replace function public.keepalive_ping()
returns timestamptz
language plpgsql security definer set search_path = public
as $$
declare ts timestamptz := now();
begin
  delete from public.keep_alive where pinged_at < ts - interval '2 days';
  insert into public.keep_alive (pinged_at, source) values (ts, 'github-actions');
  return ts;
end;
$$;

grant execute on function public.keepalive_ping() to anon;
grant execute on function public.keepalive_ping() to authenticated;
```

## Quando um projeto fica vermelho

A mensagem de erro diz o motivo. Os mais comuns:

| Mensagem | O que fazer |
|---|---|
| banco PAUSADO | Restaurar o projeto no painel do Supabase. O keep-alive não despausa. |
| faltam os secrets | Criar os dois secrets do projeto neste repo. |
| função keepalive_ping não existe | Aplicar a migration no banco do projeto. |
| chave anon errada | Regravar o secret `SUPABASE_ANON_KEY_NOME`. |

Um projeto vermelho não impede o ping dos outros.

## O que isto não resolve

O plano Free permite 2 projetos ativos por organização. Projeto pausado por
esse limite não volta com keep-alive.
