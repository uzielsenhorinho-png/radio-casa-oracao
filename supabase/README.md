# Banco de dados (Supabase)

## Arquivos

| Arquivo | O que faz |
|---|---|
| `migrations/20261229000000_fase1.sql` | Cria tabelas, funções de permissão, regras de acesso (RLS) e auditoria. |
| `migrations/20261229000100_funcoes_privadas.sql` | Move as funções de permissão para o schema `privado`. |
| `migrations/20261229000200_regioes_cargos.sql` | Regiões, pastor de região, cargos e `meu_acesso()`. |
| `functions/convidar-pessoa/` | Edge Function de convite (só presbítero). |
| `tests/_stub_supabase.sql` | Imitação mínima do Supabase para testar localmente. **Nunca aplicar no projeto real.** |
| `tests/_dados.sql` | Pessoas e congregações fictícias dos testes. |
| `tests/01..05_*.sql` | Testes pgTAP que provam o isolamento. |
| `tests/rodar.sh` | Cria um Postgres descartável, aplica tudo e roda os testes. |

Testar: `apt-get install postgresql-16 postgresql-16-pgtap` e depois `supabase/tests/rodar.sh`.

## Quem pode o quê

- **Visitante (sem login):** só congregações publicadas e ativas, avisos e cultos públicos, programas ativos e configuração do site.
- **Presbítero:** tudo, em todas as congregações. Só ele cria vínculos (função de cada pessoa), nunca o próprio.
- **Pastor e secretário:** escrevem só na própria congregação (avisos, cultos, escalas, dados da congregação).
- **Mídia:** edita a grade da rádio e a configuração do site.
- **Pastor de região** (tabela `vinculos_regiao`): o mesmo que o pastor, em todas as congregações da sua região. Não vale se o perfil ou a região estiverem desativados. Não muda a região de uma congregação nem cria vínculos.
- **Cargos:** funções da igreja; não dão permissão. O presbítero edita a lista; quem administra a congregação atribui e remove (a pessoa precisa ter vínculo nela); cada um lê os seus.
- **Obreiro e demais:** leem o que é destinado a eles; em escalas, só a própria linha, e só mudam a própria confirmação.
- **Auditoria:** registra toda alteração; só o presbítero lê; ninguém edita nem apaga.

Tesoureiro e líder já existem como funções, mas ainda não têm poder extra. Não há nada de financeiro nesta fase.

## Tabelas novas

| Tabela | Lê | Escreve |
|---|---|---|
| `regioes` | logados; visitante só `id` e `nome` das ativas | presbítero |
| `congregacoes.regiao_id` | como a congregação | presbítero |
| `vinculos_regiao` | a própria pessoa e o presbítero | presbítero (nunca o próprio) |
| `cargos` | logados | presbítero |
| `pessoa_cargos` | a própria pessoa e quem administra a congregação | quem administra a congregação |

`public.meu_acesso()` (só logados) devolve em JSON os dados do próprio usuário: `nome`, `ativo`, `e_presbitero`, `congregacoes`, `regioes` e `cargos`. Serve para montar o menu; quem protege os dados é o RLS. O "Security Advisor" pode apontar essa função por ser `security definer` exposta: é intencional.

Função de convite: `supabase functions deploy convidar-pessoa` (ver `functions/convidar-pessoa/README.md`).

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
