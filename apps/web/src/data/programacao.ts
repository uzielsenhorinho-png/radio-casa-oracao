// exemplo — será substituído pelo banco

/** 0 = domingo ... 6 = sábado (mesmo padrão de Date.getDay) */
export type DiaSemana = 0 | 1 | 2 | 3 | 4 | 5 | 6;

export interface Programa {
  nome: string;
  hora: string; // HH:MM
  dias: readonly DiaSemana[];
}

export const programas: readonly Programa[] = [
  { nome: 'Palavra da Manhã', hora: '08:00', dias: [1, 2, 3, 4, 5] },
  { nome: 'Hora do Louvor', hora: '12:00', dias: [2, 3, 4] },
  { nome: 'Culto de Oração', hora: '20:00', dias: [3] },
  { nome: 'Culto ao Vivo', hora: '10:00', dias: [0] },
  { nome: 'Jovens em Oração', hora: '21:00', dias: [5] },
];

/** Semana começando na segunda-feira. */
export const semana: readonly { dia: DiaSemana; nome: string }[] = [
  { dia: 1, nome: 'Segunda' },
  { dia: 2, nome: 'Terça' },
  { dia: 3, nome: 'Quarta' },
  { dia: 4, nome: 'Quinta' },
  { dia: 5, nome: 'Sexta' },
  { dia: 6, nome: 'Sábado' },
  { dia: 0, nome: 'Domingo' },
];

export const programasDoDia = (dia: DiaSemana): Programa[] =>
  programas.filter((p) => p.dias.includes(dia)).sort((a, b) => a.hora.localeCompare(b.hora));
