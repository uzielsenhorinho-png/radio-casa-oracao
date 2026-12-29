# Banco de dados (Supabase)

## Arquivos

| Arquivo | O que faz |
|---|---|
| `migrations/20261229000000_fase1.sql` | Cria tabelas, funções de permissão, regras de acesso (RLS) e auditoria. |
| `migrations/20261229000100_funcoes_privadas.sql` | Move as funções de permissão para o schema `privado`. |
| `migrations/20261229000200_regioes_cargos.sql` | Regiões, pastor de região, cargos e `meu_acesso()`. |
| `migrations/20261229000300_atas.sql` | Atas de reunião, digitalizações e bucket privado `atas`. |
| `migrations/20261229000400_exigir_aal2.sql` | O banco exige a verificação em 2 etapas (`aal2`) de quem tem poder administrativo. |
| `migrations/20261229000500_cargos_por_congregacao.sql` | Cada congregação passa a ter a própria lista de cargos, a partir de modelos. |
| `functions/convidar-pessoa/` | Edge Function de convite (só presbítero). |
| `migrations/20261229000600_atas_autor_secretario.sql` | O autor da ata só mantém o acesso enquanto for secretário da congregação. |
| `migrations/20261229000700_chave_2_etapas.sql` | Chave geral que liga/desliga a exigência das 2 etapas (hoje **desligada**). |
| `tests/_stub_supabase.sql` | Imitação mínima do Supabase para testar localmente. **Nunca aplicar no projeto real.** |
| `tests/_dados.sql` | Pessoas e congregações fictícias dos testes. |
| `tests/01..10_*.sql` | Testes pgTAP que provam o isolamento. |
| `tests/rodar.sh` | Cria um Postgres descartável, aplica tudo e roda os testes. |

Testar: `apt-get install postgresql-16 postgresql-16-pgtap` e depois `supabase/tests/rodar.sh`.

## Quem pode o quê

- **Visitante (sem login):** só congregações publicadas e ativas, avisos e cultos públicos, programas ativos e configuração do site.
- **Presbítero:** tudo, em todas as congregações. Só ele cria vínculos (função de cada pessoa), nunca o próprio.
- **Pastor e secretário:** escrevem só na própria congregação (avisos, cultos, escalas, dados da congregação).
- **Mídia:** edita a grade da rádio e a configuração do site.
- **Pastor de região** (tabela `vinculos_regiao`): o mesmo que o pastor, em todas as congregações da sua região. Não vale se o perfil ou a região estiverem desativados. Não muda a região de uma congregação nem cria vínculos.
- **Cargos:** funções da igreja; não dão permissão. Cada congregação tem a própria lista: quem a administra edita, atribui e remove (a pessoa precisa ter vínculo nela e o cargo tem de ser dessa congregação); o presbítero, em todas. Membros leem a lista da sua congregação e cada um lê os cargos que exerce. Congregação nova recebe cópia dos modelos ativos (Portaria, Ministro de louvor, Conselheira, Tesouraria), que só o presbítero edita; mudar um modelo não altera listas já criadas. Cargo em uso não é apagado (desative-o).
- **Obreiro e demais:** leem o que é destinado a eles; em escalas, só a própria linha, e só mudam a própria confirmação.
- **Auditoria:** registra toda alteração; só o presbítero lê; ninguém edita nem apaga.

Tesoureiro e líder já existem como funções, mas ainda não têm poder extra. Não há nada de financeiro nesta fase.

## Verificação em 2 etapas (exigida pelo banco)

**Hoje está DESLIGADA** (decisão temporária do dono, fase de testes): presbítero e pastores administram só com a senha. **Religar antes do uso real**, no SQL Editor:

```sql
update privado.configuracoes set valor='true' where chave='exigir_2_etapas';
```

Vale na hora, sem publicar nada de novo (quem estiver no painel só com senha passa a ser pedido o código). Para desligar, o mesmo comando com `'false'`. Só o dono do banco lê ou altera `privado.configuracoes`; sem a linha, a exigência vale. Ao trocar a senha, o Supabase continua pedindo o código de quem já tem o aplicativo cadastrado.

Com a chave **ligada**, o login só com senha é `aal1`; depois do código do aplicativo, `aal2`. Sem `aal2`:

- **Presbítero, pastor e pastor de região** não exercem poder administrativo (escrever ou ler dados administrativos, aprovar atas, ler a auditoria, criar vínculos, gerenciar regiões, cargos e congregações, mexer em escalas de outros). Vale também para o que viria de outra função acumulada (secretário ou mídia), em qualquer congregação.
- **Secretário e mídia** que não são presbítero nem pastor **não precisam** de 2 etapas, para não travar quem só tem senha. A senha é a única proteção dessas contas.
- **O que é da própria pessoa** continua funcionando: ler os avisos e escalas destinados a ela, confirmar a própria escala, `meu_acesso()`, e o autor ler, editar e anexar na própria ata não aprovada (enquanto for secretário da congregação dela). Como membro, também lê congregações e cultos da sua congregação.

No código: `privado.exige_2_etapas()` (a chave), `privado.sessao_forte()` (verdadeiro também com a chave desligada), `privado.precisa_2_etapas()` e `privado.sessao_suficiente()`. Ao criar regra nova: poder de presbítero usa `privado.e_presbitero()` (já exige `aal2`); de gestor, `privado.administra()`; qualquer outra concessão por papel precisa de `privado.sessao_suficiente()`. `privado.tem_papel*` sozinhas **não** olham o `aal`.

## Tabelas novas

| Tabela | Lê | Escreve |
|---|---|---|
| `regioes` | logados; visitante só `id` e `nome` das ativas | presbítero |
| `congregacoes.regiao_id` | como a congregação | presbítero |
| `vinculos_regiao` | a própria pessoa e o presbítero | presbítero (nunca o próprio) |
| `cargos_modelo` | logados | presbítero |
| `cargos` (`congregacao_id` obrigatório) | membros e quem administra a congregação | quem administra a congregação |
| `pessoa_cargos` | a própria pessoa e quem administra a congregação | quem administra a congregação |

`public.meu_acesso()` (só logados) devolve em JSON os dados do próprio usuário: `nome`, `ativo`, `aal` (nível da sessão), `precisa_2_etapas` (falso com a chave desligada), `exige_2_etapas` (a chave geral), `e_presbitero` (diz quem a pessoa é, mesmo em `aal1`), `congregacoes`, `regioes` e `cargos`. Serve para montar o menu; quem protege os dados é o RLS. O "Security Advisor" pode apontar essa função por ser `security definer` exposta: é intencional.

## Atas de reunião

Tabelas `atas` (a ata) e `ata_arquivos` (fotos/PDF do papel). Arquivos no bucket privado `atas`: até 20 MB cada; PDF, JPEG, PNG, WebP ou HEIC.

**Só o presbítero e quem escreveu a ata, enquanto for secretário da congregação dela, têm acesso** (regra do dono). Pastores, pastores de região, outros secretários, obreiros, membros e visitantes não veem nada.

| Ação | Quem |
|---|---|
| Criar | secretário da congregação ou presbítero |
| Ler, editar, anexar e remover anexo | o autor (ainda secretário) e o presbítero |
| Aprovar e reabrir | só presbítero |
| Apagar ata | só presbítero, e só se não estiver aprovada (reabrir antes) |

Ata aprovada fica travada: não muda o conteúdo nem os arquivos. O autor não pode ser trocado. Quem deixa de ser secretário da congregação (vínculo removido ou trocado) ou tem o perfil desativado perde o acesso às atas, inclusive às que escreveu; se voltar a ser secretário, o acesso volta. A auditoria guarda cópia das atas, visível só ao presbítero. Uma congregação com atas não pode ser apagada (desative-a).

Para a tela:
- Enviar para `<congregacao_id>/<ata_id>/<arquivo>` (sem subpastas, sem `upsert`) e depois gravar a linha em `ata_arquivos` com o mesmo caminho.
- Mostrar arquivos por link temporário (`createSignedUrl`); o bucket não é público. Quem receber o link abre o arquivo até ele vencer.
- Ao apagar uma ata ou anexo, remover **antes** o arquivo pela API do Storage. O banco não apaga o arquivo sozinho.

Função de convite: `supabase functions deploy convidar-pessoa` (ver `functions/convidar-pessoa/README.md`).

## Como aplicar depois (quando o projeto existir)

1. Criar o projeto em supabase.com.
2. No computador, com a Supabase CLI: `supabase init` (só na primeira vez), `supabase login`, `supabase link --project-ref <id-do-projeto>`, `supabase db push`.
3. No painel, em Authentication: desligar o cadastro aberto (as pessoas entram por convite) e exigir senha forte; ligar a verificação em duas etapas (TOTP); com a chave das 2 etapas ligada, sem ela presbítero e pastores não conseguem administrar nada.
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

- `auth.uid()` do teste lê só `request.jwt.claim.sub`; o real também lê `request.jwt.claims`. `auth.jwt()` do teste lê `request.jwt.claims` (o teste define só o `aal`).
- `auth.users` do teste tem só `id` e `email`.
- O papel `dono` imita o `postgres` do Supabase (não superusuário, com `BYPASSRLS`). As funções de permissão dependem desse `BYPASSRLS`.
- Não há API (PostgREST), login, Storage nem Realtime no teste.
- O `storage` do teste é só uma imitação (tabelas `buckets` e `objects` e `foldername`): prova as políticas, mas não o envio de arquivos, o limite de tamanho, os tipos permitidos nem os links temporários. O real tem mais colunas, o dono das tabelas é outro (`supabase_storage_admin`) e não deixa apagar de `storage.objects` por SQL direto, só pela API. Depois do `db push`, vale conferir o "Security Advisor" do painel e repetir um teste pela API com usuários reais.

## Para decidir

- A auditoria guarda cópia dos dados (inclusive nome e telefone) para sempre. Pela LGPD, convém definir um prazo de guarda.
- Perfis não são apagados pelo sistema, só desativados.
