# CLAUDE.md — Memória do projeto

> Este arquivo é lido automaticamente pelo Claude em toda conversa sobre este projeto.
> Escrito com base no que foi possível confirmar no código (novembro de 2026).

## O que é o projeto

Site da **Casa de Oração do Senhor Jesus Cristo**, apresentado como "Rádio Oficial"
(título da página: "Casa de Oração do Senhor Jesus Cristo — Rádio Oficial").
Domínio configurado: **casadojesuscristo.com.br** (arquivo `CNAME`).

O site tem duas partes, tudo no mesmo arquivo:

1. **Site público** (para membros e visitantes): início com versículo, lista de
   congregações filtrada por cidade, galeria de fotos, seção "Sobre / Nossa missão",
   links de redes sociais (Instagram, YouTube, Facebook, WhatsApp, TikTok) e rodapé.
2. **Área restrita — RETIRADA DO AR em dezembro de 2026** por decisão do dono, por ser
   insegura (login só no navegador, senhas no código). Ela existia até o commit
   `f46a642` (consultar o histórico do git se precisar de referência) e será refeita no
   sistema novo. Como funcionava:
   - **Admin**: escalas, avisos, obreiros, programação, congregações, informações da
     igreja, visual, usuários, alterar senha e relatórios financeiros de todas as filiais
     (com gráfico).
   - **Pastor**: o mesmo do admin, menos "Usuários"; no financeiro, preenche o
     relatório mensal da sua filial (dízimos, ofertas, despesas, repasse).
   - **Marketing**: redes sociais, cores do site, galeria de fotos, imagem de fundo,
     alterar senha.
   - **Obreiro**: vê avisos e escalas e confirma presença.

## Tecnologias

- Um único arquivo **HTML** (`index.html`, ~2.400 linhas) com CSS e JavaScript puros
  dentro dele. Não há framework, não há etapa de "build", não há `package.json`.
- Fontes do Google Fonts (Cormorant Garamond e Jost).
- Desde a retirada da área restrita, o conteúdo do site público fica fixo no objeto
  `DADOS` dentro do `index.html` (nome, versículo, Instagram, lista de congregações).
  Não existe servidor nem banco de dados (o sistema novo usará Supabase; ver Decisões).

## Como rodar, testar e publicar

- **Rodar**: abrir o `index.html` no navegador (ou servir a pasta com qualquer servidor
  estático simples).
- **Testar**: não há testes automatizados no repositório.
- **Publicar**: o arquivo `CNAME` indica hospedagem pelo **GitHub Pages** com o domínio
  casadojesuscristo.com.br. Pelo histórico, as atualizações são feitas enviando o
  `index.html` direto pelo site do GitHub ("Add files via upload") no branch `main`.
  (A configuração do Pages em si fica no GitHub e não dá para confirmar pelo código.)

## Publicação (IMPORTANTE)

O GitHub Pages está configurado para publicar a pasta **`docs/` do branch `main`**
(confirmado pelo log de build em dez/2026). **O que vai ao ar é o conteúdo de `docs/`**
(`docs/index.html`, `docs/CNAME`, `docs/.nojekyll`, `docs/previa/`). Os arquivos da raiz
(`index.html`, `CNAME`, `previa/`) são cópias antigas que não são publicadas; ao mudar o
site, mudar em `docs/`. Entre nov e dez/2026 nenhuma atualização foi ao ar porque `docs/`
não existia (builds do Pages falhando).

### Endereço de desenvolvimento (dez/2026)

O domínio **casadojesuscristo.com.br não funciona** ("servidor não encontrado": o DNS não
aponta para o GitHub — domínio não registrado, vencido ou sem configuração; a confirmar
com o dono). Por isso o `docs/CNAME` foi **retirado** e o site passou a responder no
endereço do GitHub:
- Site atual: https://uzielsenhorinho-png.github.io/radio-casa-oracao/
- **Sistema novo (desenvolvimento):** https://uzielsenhorinho-png.github.io/radio-casa-oracao/previa/
  (build: `npx astro build --site https://uzielsenhorinho-png.github.io --base /radio-casa-oracao/previa`).
Quando o domínio for configurado (registros A do GitHub Pages + CNAME www), recolocar
`docs/CNAME` e gerar a prévia de novo com `--base /previa`.

## Organização dos arquivos

```
index.html   → o site inteiro (público + área restrita)
CNAME        → domínio do GitHub Pages
CLAUDE.md    → esta memória
```

Dentro do `index.html`:
- Linhas iniciais: estilos (CSS), com as cores do site em `:root` e os estilos da área
  admin em `#area-admin`.
- `#site-publico`: o HTML do site público.
- `#area-admin`: tela de login, painel admin/pastor/marketing e painel do obreiro.
- `<script>`: funções `db()` / `gravarDb()` (dados padrão e gravação no navegador),
  `rotear()` (troca entre site público e área restrita), `fazerLogin()`, criação dos
  painéis (`criarPainel...`) e, no final, o módulo financeiro (`initFinanceiro`,
  filiais e relatórios), que é "injetado" no painel admin.

## O que parece pronto

- Visual do site público, menu, rolagem suave, versão para celular.
- Login com bloqueio após 5 tentativas erradas (5 minutos) e sessão de 2 horas.
- Painéis de cada tipo de usuário com cadastro/remoção de escalas, avisos,
  programação, congregações, galeria, redes sociais, cores, usuários e filiais.
- Relatórios financeiros mensais por filial, com fechar/reabrir relatório.
- Proteção básica contra código malicioso nos textos (função `sanitizar`).

## O que parece incompleto ou com problema

> Situação após a retirada da área restrita (dezembro de 2026): os itens 1, 2, 6 e 7
> abaixo deixaram de valer para o site no ar, mas as senhas antigas continuam no
> histórico do git e devem ser consideradas vazadas (nunca reutilizá-las).

1. **Os dados não são compartilhados entre pessoas.** Como tudo fica no `localStorage`,
   o que o admin/marketing muda (fotos, congregações, avisos, escalas, financeiro...)
   aparece **só no navegador de quem mudou**. Visitantes, obreiros e pastores em outros
   aparelhos não veem essas mudanças. Para funcionar de verdade é preciso um banco de
   dados/servidor (ex.: um serviço online).
2. **Senhas expostas.** As senhas iniciais de admin, pastor, obreiro, marketing e das
   filiais estão escritas no próprio código, que é público. Qualquer pessoa pode lê-las.
   O login é feito no navegador, então não oferece segurança real. Os dados
   financeiros também ficam sem proteção.
3. **Não existe player de rádio.** Apesar do nome "Rádio Oficial", não há player de
   áudio nem link de transmissão. Há um campo `liveUrl` vazio e uma prévia de botão
   "Ouvir ao vivo" só na tela de cores do marketing.
4. **A programação não aparece no site público.** O admin edita a programação, mas o
   site público não tem o lugar (`pub-programacao`) onde ela seria exibida.
5. **Textos e números de exemplo**: estatísticas na seção "Sobre" (5k+ ouvintes,
   12 programas, 3 anos, 24h), escalas/avisos de exemplo de 2025, filiais de exemplo
   ("Filial Central/Norte/Sul") e links de exemplo nas redes sociais. Rodapé com © 2025.
6. A função `salvarLanc` aparece duas vezes no código (a segunda substitui a primeira).
7. Um trecho no início do script sempre recria o usuário "marketing" com a senha
   padrão a cada visita, desfazendo uma troca de senha desse usuário.

## Como trabalhar com o dono

- O dono **não é programador**. Responder sempre em **português do Brasil**, com
  linguagem simples, sem jargão técnico (ou explicando quando for inevitável).
- **Explicar o plano antes de qualquer mudança grande** e esperar a aprovação.
- **Nunca pedir senhas, chaves secretas ou dados bancários no chat.** Se algo precisar
  de credencial, explicar onde o próprio dono deve configurar.
- Lembrar que o site é publicado direto do branch `main`: mudanças enviadas ali vão
  ao ar.
- Quando usar os agentes (assistentes) do oh-my-claudecode, **informar ao dono, no
  final, o que cada agente fez**, em linguagem simples.

## Sistema novo (em construção — tudo no branch `main` desde dez/2026)

- Por pedido do dono, **todo o trabalho fica no branch `main`** (o `nova-plataforma` e o
  `teste-oh-my-claudecode` foram juntados ao `main`; o plugin oh-my-claudecode também).
- `apps/web/`: site público + painel novos em Astro (tema Claridade/Vigília). O site
  principal no ar continua sendo `docs/index.html`; a **prévia** é gerada com
  `npx astro build --base /previa` (com `PUBLIC_SUPABASE_URL` e
  `PUBLIC_SUPABASE_ANON_KEY`) e copiada para `docs/previa/`.
- `supabase/`: banco de dados (migrações SQL 000000..000600 + 344 testes pgTAP;
  rodar com `supabase/tests/rodar.sh`). Todas aplicadas no projeto da igreja.
- Projeto Supabase da igreja: **casa-oracao** (ref `hsovqkiazrnqcvclyrxy`, região São
  Paulo, plano grátis, organização "Atlas" do dono). Migrações da Fase 1 já aplicadas;
  cadastro aberto desligado; verificação em duas etapas (TOTP) habilitada; Security
  Advisor sem avisos. Os outros projetos da organização (Atlas, atlas-teste) são de
  outro trabalho: **não mexer**.
- A senha do banco não está guardada em lugar nenhum do projeto; se precisar, o dono
  redefine no painel do Supabase. As migrações são aplicadas pela API de gestão do
  Supabase com a credencial salva no ambiente (nunca no git).
- Plano grátis "dorme" após ~7 dias sem uso: o dono disse que depois cuida do plano.
- **Verificação em 2 etapas DESLIGADA temporariamente** (pedido do dono, fase de testes,
  dez/2026). Chave no banco: `privado.configuracoes` (`exigir_2_etapas` = false). Para
  **religar antes de qualquer dado real**: `update privado.configuracoes set valor='true'
  where chave='exigir_2_etapas';` (o painel e o convite passam a exigir de novo sozinhos).
- **Conta de TESTE** (criada a pedido do dono, dez/2026): `presbitero.teste@example.com`,
  perfil "Presbítero (TESTE)", presbítero da Sede — Alvorada. Senha informada só ao dono
  no chat (não guardada no projeto). **Apagar antes do uso real** (Authentication > Users
  no Supabase; o perfil e o vínculo saem junto).

## Decisões do dono

- **Remodelar todo o projeto** (decidido em novembro de 2026).
- Usar o site **https://121cc.com/** como base/referência para a remodelação
  (inspiração de estrutura e estilo, sem copiar marca, textos ou imagens de lá).
  Ainda não foi analisado: o acesso a esse site foi bloqueado na conversa em que o
  dono pediu. Para analisar, usar uma conversa no ambiente **radio-casa-oracao**,
  que já libera o acesso ao 121cc.com.
- Antes de começar a remodelação, mostrar ao dono um plano simples e esperar a
  aprovação.
- **O objetivo mudou (dezembro de 2026): virar um sistema completo de gestão da
  igreja**, e não só um site de rádio. A rádio continua como uma das partes.
  - Hierarquia citada pelo dono: o **pastor principal (presbítero)** coordena todas
    as congregações; abaixo dele, cada pessoa tem sua função (pastores, obreiros etc.).
  - Áreas citadas: obreiros, obras, escalas da semana ("salas da semana" na fala do
    dono; confirmar), rádio — "e por aí vai".
  - Os agentes (plugin oh-my-claudecode, no ramo `teste-oh-my-claudecode`) têm
    liberdade para propor e criar funções e áreas, **sempre com extrema segurança**.
- Começar pela **parte visual**. Em dezembro de 2026 foram mostradas 3 propostas
  de página inicial (A · Clássico Sagrado, B · Rádio Moderna, C · Luz e
  Acolhimento); a escolha ainda está pendente.
- O dono quer receber **imagens** das telas ao longo do trabalho, sempre que fizer
  sentido.
- **Feedback do dono (dez/2026) sobre a revisão de cores/textos:** "esperava resultados
  melhores" — o visual ficou **sem impacto**, **mudou pouco** e **falta emoção/identidade
  de igreja**. Próximas propostas devem ser **ousadas e transformadoras** (modo de criação
  nova do Impeccable: direção + "mundo" visual + comps), mostradas como **prévia com
  várias direções** antes de aplicar. A igreja **ainda não tem fotos nem logotipo** para
  enviar: usar arte/ilustração própria (sem cruz).
- **Identidade visual: a igreja NÃO usa a cruz como símbolo.** Nunca usar cruz em
  logo, ícone, favicon, fundo ou decoração. O arco pode ser usado com moderação; para a
  área restrita, a ideia do dono é uma **porta** (ex.: porta desenhada no centro do arco).
- O dono **não gostou da Proposta A** aplicada no site novo. Pediu para remodelar as
  cores com base nos sistemas e sites pesquisados (referências externas).
- **Visual escolhido (dezembro de 2026):** tema **Claridade** (branco, azul #1F4FD8,
  amarelo) no modo claro e **cores do tema Vigília** (quase preto, papel, laranja) no
  modo noturno — **mesmo desenho e mesmas fontes nos dois modos, só as cores mudam**.
  O site segue o modo do aparelho e tem botão sol/lua. Marca provisória: monograma "CO"
  (trocar se a igreja tiver logotipo).

## Informações passadas pelo dono

- **Congregações:** entre 6 e 20, contando a sede. Cidades citadas pelo dono (RS):
  Porto Alegre, Viamão, Alvorada, Canoas, Gravataí, Sapiranga, Estância Velha e uma
  em **Santa Catarina** (cidade a confirmar). **A sede é em Alvorada** (já cadastrada
  no banco como "Sede — Alvorada"). Os endereços ainda não foram informados.
- **Dízimos e ofertas:** o sistema deve guardar **as duas coisas** — os totais por
  culto/mês **e** quanto cada pessoa contribuiu. Valor por pessoa é dado sensível:
  acesso restrito (tesouraria, pastor da congregação, presbítero), auditoria e LGPD.
- **Ministérios:** a igreja **não** tem células, EBD nem ministério infantil com
  controle de entrada/saída (não criar esses módulos por enquanto).
- **Rádio:** ainda **não transmite**; será preciso escolher um serviço de transmissão.
- **Atas de reunião:** em cada reunião uma pessoa escreve a ata. O sistema deve
  **guardar as atas** e permitir **enviar a digitalização** (foto/PDF da ata em papel).
  **Acesso às atas: somente o presbítero e a pessoa que escreveu a ata** (nem pastores,
  nem pastor de região, nem obreiros). Só o presbítero aprova; aprovada, fica travada.
  Quem escreve a ata é o **secretário** (confirmado pelo dono).
  Quem **deixa de ser secretário perde o acesso** às atas (inclusive às que escreveu).
  Secretário **não** precisa de verificação em 2 etapas por enquanto (só presbítero e
  pastores precisam).
- **Hierarquia (a confirmar):** no topo o **presbítero**; abaixo dele, um **pastor
  responsável por uma região** (grupo de congregações). Regiões, sede, responsável por
  congregação e quem nomeia quem ainda não foram informados.
- **Cargos/funções citados (lista incompleta — o dono não lembrou do resto):**
  portaria, ministro de louvor, conselheira, tesouraria. Por isso as funções devem
  ser uma **lista editável no sistema** (o presbítero cadastra novas), e não fixa no código.

- Instagram da Casa de Oração: https://www.instagram.com/casadeoracaodosenhorjesuscrist
  (ainda não está colocado no site).
