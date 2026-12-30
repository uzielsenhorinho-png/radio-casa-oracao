# Kit do Designer — para levar a outros projetos

Este kit junta **tudo o que o "designer" usou** no projeto da Casa de Oração, para você
repetir o mesmo jeito de trabalhar em qualquer outro projeto (por exemplo, o Atlas).

> O "designer" não é uma pessoa nem um programa separado: é o Claude trabalhando com
> **três ferramentas (plugins)** e um **jeito organizado de trabalhar**. Levando as
> ferramentas e as instruções abaixo, o outro projeto ganha o mesmo designer.

---

## 1. As ferramentas (plugins) — instalar no outro projeto

Abra o Claude Code **na pasta do outro projeto** e rode, um por vez:

```
/plugin marketplace add https://github.com/Yeachan-Heo/oh-my-claudecode
/plugin install oh-my-claudecode@omc
/plugin marketplace add https://github.com/emilkowalski/skills
/plugin install emil@emilkowalski
/plugin marketplace add https://github.com/pbakaus/impeccable
/plugin install impeccable@impeccable
```

Ou, se preferir que fique gravado no próprio projeto (todos que abrirem o projeto
ganham as ferramentas), peça ao Claude: *"instale os plugins oh-my-claudecode, emil e
impeccable no escopo do projeto"*. Ele usa `claude plugin install ... --scope project`,
e isso cria o arquivo `.claude/settings.json` (igual ao deste projeto).

| Ferramenta | Para que serve | Autor / licença |
|---|---|---|
| **oh-my-claudecode** | Equipe de agentes: designer, executor, revisor, verificador, arquiteto, pesquisador | Yeachan Heo (MIT) |
| **Emil Kowalski (skills)** | Capricho visual, animações, cara de aplicativo no celular, teste de "pior caso" | Emil Kowalski (MIT) |
| **Impeccable** | Revisor de design: dá nota, aponta o visual "genérico de IA", audita e faz o acabamento | Paul Bakaus (Apache-2.0) |

---

## 2. O jeito de trabalhar (o que deu certo aqui)

1. **Contar ao Claude o objetivo e o público** (quem vai usar, o que precisa sentir).
   Ele grava isso em `PRODUCT.md` e o estilo visual em `DESIGN.md`
   (comando: `/impeccable init` e `/impeccable document`).
2. **Pedir várias direções ousadas antes de construir** — "me mostre 3 direções bem
   diferentes, com prévia em imagem, antes de aplicar". Escolher uma.
3. **Imagens de alto nível são o que dá o acabamento profissional** (lição aprendida:
   sem imagens fortes, o site fica "correto, mas sem impacto"). Usar fotos reais quando
   houver; se não houver, gerar imagens com IA em **alta resolução** (veja `PROMPTS-IMAGENS.md`).
4. **Construir numa cópia separada** e só aplicar no projeto de verdade depois da sua
   aprovação.
5. **Revisão independente**: depois que o designer termina, outro agente que **não
   participou** avalia e dá nota (agente `impeccable:impeccable-finish-reviewer`).
   O designer corrige e o revisor avalia de novo.
6. **Verificação**: testes no celular e no computador, modo claro e escuro, antes de
   publicar.
7. **Sempre receber imagens de antes/depois** e um relatório do que cada agente fez.

### Frases prontas para pedir ao Claude no outro projeto

- *"Use o designer com as ferramentas Impeccable e Emil para criar 3 direções visuais
  ousadas para [o site/sistema], com prévia em imagem, sem aplicar nada ainda."*
- *"Gere imagens profissionais em alta resolução para [seção], no estilo de foto de
  estúdio, e me mostre antes de usar."*
- *"Coloque o revisor independente do Impeccable para dar nota e listar correções."*
- *"Rode o teste de pior caso (break-ui) e o acabamento para celular (mobile-native)."*

---

## 3. O agente designer (levar para o outro projeto)

O arquivo **`agente/designer-profissional.md`** é o próprio agente, com tudo o que
aprendemos aqui (jeito de trabalhar, regras de qualidade, erros a evitar e relatório em
português simples). Para usar em outro projeto:

1. Copie o arquivo para a pasta **`.claude/agents/`** do outro projeto
   (crie a pasta se não existir).
2. Na próxima conversa nesse projeto, ele aparece como o agente **designer-profissional**.
3. Peça: *"Use o designer-profissional para …"*.

Ele funciona melhor com os plugins **Impeccable** e **Emil** instalados (seção 1).

## 4. O que está nesta pasta

| Arquivo | O que é |
|---|---|
| `README.md` | Este guia |
| `agente/designer-profissional.md` | O agente designer, pronto para copiar para `.claude/agents/` |
| `PROMPTS-IMAGENS.md` | Os textos usados para gerar as imagens, e a receita para novas |
| `LICOES-DA-REVISAO.md` | O que o revisor independente apontou (nota 6/10) — checklist para não repetir os erros |
| `exemplo-casa-de-oracao/DESIGN.md` e `PRODUCT.md` | Exemplo de como ficam os arquivos de produto e de estilo |
| `exemplo-casa-de-oracao/temas/` | As cores do modo claro (Claridade) e do modo noturno (Vigília), para reaproveitar ou adaptar |
| `imagens/` | As 6 imagens geradas (1280×720). **São da Casa de Oração**; em outro projeto, gere imagens próprias |

⚠️ As cores e imagens são **da identidade da Casa de Oração**. No outro projeto, use como
referência de qualidade, não copie a identidade.
