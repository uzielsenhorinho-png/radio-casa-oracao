# Desenho

Um só desenho, dois conjuntos de cores: **Claridade** (claro) e cores **Vigília** (noturno). Arquivos em `src/styles/temas/`.

## Cores (papéis)
| Papel | Claro | Noturno |
|---|---|---|
| fundo / fundo alternado | #FFFFFF / #F2F4FA | #11100F / #191716 |
| superfície | #FFFFFF | #211E1C |
| título / texto / apoio | #16244D / #232B40 / #4A546C | #F9F4E9 / #EEE9E0 / #B8B0A5 |
| marca e botão | #2449B0 (texto branco) | #FF944D (texto #1D1007) |
| destaque | #FFCD5C | #FF944D |

Estados: ok (verde), erro (vermelho), atenção (âmbar), sempre com texto junto.

## Letras
Sora 700 nos títulos, Figtree 400/500/600 no texto. Corpo 16–17 px; nada abaixo de 13 px; apoio 15 px. Números de horário e data alinhados (`tabular-nums`). Sem rótulo em caixa alta acima de título.

## Formas
Raio 14 px (cartão), 12 px (botão e campo). Sem faixa colorida em um só lado de cartão: usar borda inteira ou fundo tingido. Sombra suave, nunca halo.

## Site de visitas
Página longa em seções de tela cheia, com uma foto grande por assunto: porta (dia no claro, anoitecer no noturno), salão, comunidade, rádio e lamparina. Fotos em `src/assets/`, geradas por IA (avisar "Imagens ilustrativas" no rodapé), sempre pelo `<Picture>` do Astro (`src/lib/foto.ts`). Texto sobre foto só com véu de gradiente. Listas em letra grande com linha fina, sem grade de cartõezinhos. Rádio e oração são escuras nos dois modos. No celular o menu abre por botão.

## Movimento
`--ease-out: cubic-bezier(.23,1,.32,1)`. Toque: `scale(.97)` em 140 ms. Janela: 220 ms (no celular sobe de baixo). Nada acima de 300 ms fora a entrada da capa (600 ms no texto, 1,4 s no ajuste lento da foto). Efeito de mouse só com `(hover: hover)`. Movimento reduzido: sem deslocamento, mantém troca de cor e opacidade.

## Celular
Áreas seguras (`env(safe-area-inset-*)`), `100dvh`, campos com 16 px (não dão zoom), botões principais de 48 px, janela de formulário encostada embaixo com os botões sempre visíveis.
