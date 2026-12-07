#!/usr/bin/env bash
# Cadastra um projeto no keep-alive central: lê a URL e a chave anon do arquivo
# de ambiente do projeto e grava os dois secrets neste repo. Não imprime valores.
#
# Uso:  ./cadastrar-projeto.sh NOME "/caminho/da/pasta/do/projeto"
#       NOME em maiúsculas, igual ao da lista `projeto` do workflow.
set -euo pipefail

REPO="${KEEPALIVE_REPO:-seucamarao/supabase-keepalive}"
NOME="${1:?faltou o NOME (ex.: PLANEJAMENTO)}"
PASTA="${2:?faltou a pasta do projeto}"
ARQ="${ARQUIVO_ENV:-$PASTA/.env}"

[[ "$NOME" =~ ^[A-Z][A-Z0-9_]*$ ]] || { echo "✗ NOME deve ser MAIÚSCULAS, números e _ (veio: $NOME)"; exit 1; }
[ -f "$ARQ" ] || { echo "✗ não achei $ARQ"; exit 1; }

# Primeiro valor não vazio entre os nomes de variável dados, sem aspas.
valor() {
  local n v
  for n in "$@"; do
    v=$(grep -E "^[[:space:]]*(export[[:space:]]+)?$n=" "$ARQ" | head -1 | cut -d= -f2- | tr -d '\r' \
        | sed -E "s/^[[:space:]]*[\"']?//; s/[\"']?[[:space:]]*$//") || true
    if [ -n "$v" ]; then printf '%s' "$v"; return 0; fi
  done
  return 1
}

URL=$(valor VITE_SUPABASE_URL SUPABASE_URL NEXT_PUBLIC_SUPABASE_URL) \
  || { echo "✗ não achei a URL do Supabase em $ARQ"; exit 1; }
KEY=$(valor VITE_SUPABASE_ANON_KEY VITE_SUPABASE_PUBLISHABLE_KEY SUPABASE_ANON_KEY NEXT_PUBLIC_SUPABASE_ANON_KEY) \
  || { echo "✗ não achei a chave anon/publishable em $ARQ"; exit 1; }

[[ "$URL" =~ ^https://[a-z0-9]+\.supabase\.co/?$ ]] || { echo "✗ a URL não parece de um projeto Supabase"; exit 1; }

# Trava: nunca a service_role / secret key.
if [[ "$KEY" == sb_secret_* ]]; then echo "✗ essa é uma secret key, não a publishable"; exit 1; fi
if [[ "$KEY" == eyJ* ]]; then
  corpo=$(printf '%s' "$KEY" | cut -d. -f2 | tr '_-' '/+')
  while [ $(( ${#corpo} % 4 )) -ne 0 ]; do corpo="$corpo="; done
  if printf '%s' "$corpo" | base64 -d 2>/dev/null | grep -q '"role":[[:space:]]*"service_role"'; then
    echo "✗ essa é a chave service_role — não vou gravar"; exit 1
  fi
fi

if [ "${SO_CONFERIR:-}" = "1" ]; then echo "✓ $NOME: URL e chave anon encontradas e válidas (nada gravado)"; exit 0; fi

printf '%s' "$URL" | gh secret set "SUPABASE_URL_$NOME" --repo "$REPO"
printf '%s' "$KEY" | gh secret set "SUPABASE_ANON_KEY_$NOME" --repo "$REPO"
echo "✓ $NOME cadastrado em $REPO"
