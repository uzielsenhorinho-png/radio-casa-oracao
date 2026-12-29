/**
 * PONTO ÚNICO para escolher o visual do site: troque o nome em TEMA_PADRAO.
 * Opções: 'oliveira' | 'claridade' | 'vigilia' (arquivos em src/styles/temas/).
 * A Claridade tem também o modo noturno: mesma estrutura, com as cores do Vigília.
 * Para só experimentar, sem editar: PUBLIC_TEMA=vigilia npm run build
 */
const TEMA_PADRAO = 'claridade';

export const temas = {
  oliveira: { nome: 'Oliveira', corNavegador: '#1f3a2e' },
  claridade: { nome: 'Claridade', corNavegador: '#ffffff' },
  vigilia: { nome: 'Vigília', corNavegador: '#0e0f12' },
} as const;

export type Tema = keyof typeof temas;

const pedido = import.meta.env.PUBLIC_TEMA ?? '';
export const temaAtivo: Tema = Object.hasOwn(temas, pedido) ? (pedido as Tema) : TEMA_PADRAO;
