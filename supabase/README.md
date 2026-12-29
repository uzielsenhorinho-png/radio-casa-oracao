# Banco de dados (Supabase) — Fase 1

## Arquivos

| Arquivo | O que faz |
|---|---|
| `migrations/20261229000000_fase1.sql` | Cria tabelas, funções de permissão, regras de acesso (RLS) e auditoria. |
| `tests/_stub_supabase.sql` | Imitação mínima do Supabase para testar localmente. **Nunca aplicar no projeto real.** |
| `tests/_dados.sql` | Pessoas e congregações fictícias dos testes. |
| `tests/01..04_*.sql` | Testes pgTAP que provam o isolamento. |
| `tests/rodar.sh` | Cria um Postgres descartável, aplica tudo e roda os testes. |

Testar: `apt-get install postgresql-16 postgresql-16-pgtap` e depois `supabase/tests/rodar.sh`.

## Quem pode o quê

- **Visitante (sem login):** só congregações publicadas e ativas, avisos e cultos públicos, programas ativos e configuração do site.
- **Presbítero:** tudo, em todas as congregações. Só ele cria vínculos (função de cada pessoa), nunca o próprio.
- **Pastor e secretário:** escrevem só na própria congregação (avisos, cultos, escalas, dados da congregação).
- **Mídia:** edita a grade da rádio e a configuração do site.
- **Obreiro e demais:** leem o que é destinado a eles; em escalas, só a própria linha, e só mudam a própria confirmação.
- **Auditoria:** registra toda alteração; só o presbítero lê; ninguém edita nem apaga.

Tesoureiro e líder já existem como funções, mas ainda não têm poder extra. Não há nada de financeiro nesta fase.

## Como aplicar depois (quando o projeto existir)

1. Criar o projeto em supabase.com.
2. No computador, com a Supabase CLI: `supabase init` (só na primeira vez), `supabase login`, `supabase link --project-ref <id-do-projeto>`, `supabase db push`.
3. No painel, em Authentication: desligar o cadastro aberto (as pessoas entram por convite) e exigir senha forte; ligar verificação em duas etapas para presbítero e pastores.
4. Criar o primeiro presbítero: convidar o usuário pelo painel e, no SQL Editor, rodar (trocando os valores):

```sql
insert into public.congregacoes (nome, cidade, sede) values ('Sede', 'Cidade', true);
insert into public.perfis (id, nome) select id, 'Nome' from auth.users where email = 'email@exemplo.com';
insert into public.vinculos (perfil_id, congregacao_id, papel)
  select u.id, c.id, 'presbitero' from auth.users u, public.congregacoes c
  where u.email = 'email@exemplo.com' and c.sede;
```

## Segurança

- A chave **service_role nunca vai para o frontend nem para o git**: ela ignora todas as regras. No site, usar apenas a URL do projeto e a chave pública (`anon`).
- Senha do banco e tokens também ficam fora do git.
- `config_site` é público: não guardar segredos nela.
- Toda tabela nova precisa de `enable` + `force row level security`, `grant` explícito, políticas e gatilho de auditoria.
- Toda função nova precisa de `revoke execute ... from public, anon` (o Postgres libera para todos por padrão).

## Diferenças entre o teste local e o Supabase real

- `auth.uid()` do teste lê só `request.jwt.claim.sub`; o real também lê `request.jwt.claims`.
- `auth.users` do teste tem só `id` e `email`.
- O papel `dono` imita o `postgres` do Supabase (não superusuário, com `BYPASSRLS`). As funções de permissão dependem desse `BYPASSRLS`.
- Não há API (PostgREST), login, Storage nem Realtime no teste. Depois do `db push`, vale conferir o "Security Advisor" do painel e repetir um teste pela API com usuários reais.

## Para decidir

- A auditoria guarda cópia dos dados (inclusive nome e telefone) para sempre. Pela LGPD, convém definir um prazo de guarda.
- Perfis não são apagados pelo sistema, só desativados.
