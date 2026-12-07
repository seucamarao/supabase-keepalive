# Prompt: incluir um projeto no keep-alive central

Abra o Claude Code **na pasta do projeto** que usa Supabase Free e cole o texto abaixo.

```text
Você é meu assistente de dev. Inclua ESTE projeto no meu keep-alive central do Supabase (plano Free), do início ao fim, e só me pergunte o que realmente não conseguir resolver sozinho.

Como o keep-alive funciona aqui — leia antes de agir:
- Ele NÃO mora neste repositório. Mora num repo PÚBLICO só para isso: seucamarao/supabase-keepalive. Um workflow lá pinga todos os meus projetos a cada 2h, com 3 gravações por projeto.
- Motivo: Actions em repo público não gasta a cota de minutos da conta. Quando cada repo privado tinha o seu workflow, a cota acabava no fim do mês, todos paravam juntos por dias e os bancos eram pausados. Portanto: NÃO crie workflow de keep-alive neste repo, e não aumente frequência em repo privado.
- O Supabase só conta ESCRITA real. Leitura com a chave anon bate no RLS, volta vazia e não conta. E uma gravação por dia não bastou — por isso 3 por execução.

Passos:

1. DESCARTE O QUE KEEP-ALIVE NÃO RESOLVE. Veja o estado do projeto (supabase projects list, se eu estiver logado).
   - Se estiver PAUSADO: pare e me peça para restaurar no painel do Supabase. Keep-alive não despausa.
   - O Free permite só 2 projetos ativos por organização. Se a pausa for por esse limite, me avise: keep-alive não adianta.

2. BANCO. Ache o project ref (supabase/config.toml ou a URL). Crie a tabela e a função abaixo do jeito que ESTE projeto trabalha:
   - Com supabase/migrations: migration nova no padrão do repo. Rode `supabase migration list` e confirme que só ela está pendente; me mostre e peça meu OK antes do `supabase db push`.
   - Sem migrations: aplique pelo CLI se tiver acesso; senão me entregue o SQL e diga onde colar (Dashboard → SQL Editor → Run).
   - Se a tabela/função já existirem no banco mas não em migration, crie a migration mesmo assim (é idempotente).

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

   Não adicione keep_alive à publication do realtime.

3. TIPOS. Se houver tipos gerados do Supabase (ex.: src/integrations/supabase/types.ts), regenere e rode o typecheck.

4. SECRETS NO REPO CENTRAL. Escolha um NOME em maiúsculas para o projeto (ex.: PLANEJAMENTO). Os secrets são SUPABASE_URL_<NOME> e SUPABASE_ANON_KEY_<NOME>, no repo seucamarao/supabase-keepalive (confira com `gh auth status` que o gh está na conta seucamarao).
   - Se você tiver a chave anon por um caminho permitido (ex.: `supabase projects api-keys`), grave com `gh secret set`, passando o valor por pipe, sem imprimir.
   - Se o meu harness bloquear a leitura do arquivo de ambiente, NÃO contorne o bloqueio. Me peça para rodar, no meu terminal:
     "<pasta do repo supabase-keepalive>/cadastrar-projeto.sh" <NOME> "<pasta deste projeto>"

5. LISTA DO WORKFLOW. No repo seucamarao/supabase-keepalive, acrescente <NOME> à lista `projeto` de .github/workflows/keepalive.yml, se ainda não estiver. Commite só essa linha e dê push.

6. PROVE. Dispare o workflow central (`gh workflow run keepalive.yml --repo seucamarao/supabase-keepalive`) e me mostre as 3 linhas "✓ <NOME> #N HTTP 200 → <timestamp>" do log. Se o job do projeto ficar vermelho, a mensagem de erro diz o motivo: me mostre e corrija.

7. LIMPEZA. Só depois do passo 6 verde: se este repo tiver um workflow de keep-alive antigo (.github/workflows/supabase-keepalive.yml), apague-o, commite só isso e dê push. Me avise se o push dispara deploy.

Regras:
- Nunca use a service_role nem secret key — só a anon/publishable, que é pública por design.
- Não imprima chaves nem conteúdo de arquivo de ambiente em respostas, commits ou logs.
- Não commite nenhum arquivo que não seja desta mudança.
- Se faltar acesso em algum passo, diga exatamente o que precisa e siga com o resto.
- No fim, diga o que ficou verificado e o que não ficou.
```
