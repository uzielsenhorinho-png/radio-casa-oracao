/** Quem a pessoa é (RPC meu_acesso) e o que mostrar. Serve só para a tela: quem protege é o banco. */
import { supabase } from './supabase';
import { dados } from './erros';

export const PAPEIS = {
  presbitero: 'Presbítero',
  pastor: 'Pastor',
  secretario: 'Secretário(a)',
  tesoureiro: 'Tesoureiro(a)',
  lider: 'Líder',
  midia: 'Mídia',
  obreiro: 'Obreiro(a)',
  membro: 'Membro',
} as const;
export type Papel = keyof typeof PAPEIS;

export interface Acesso {
  id: string;
  nome: string;
  e_presbitero: boolean;
  vinculos: { congregacao_id: string; congregacao_nome: string; papel: Papel }[];
  regioes: { regiao_id: string; regiao_nome: string }[];
  cargos: unknown[];
}

export interface Congregacao {
  id: string;
  nome: string;
  cidade: string;
  endereco: string | null;
  sede: boolean;
  ativa: boolean;
  publicada: boolean;
  regiao_id?: string | null;
}

export async function carregarAcesso(id: string): Promise<Acesso> {
  // A função do banco chama a lista de vínculos de "congregacoes".
  const bruto = dados(await supabase().rpc('meu_acesso')) as (Partial<Acesso> & { congregacoes?: Acesso['vinculos'] }) | null;
  return {
    id,
    nome: bruto?.nome ?? '',
    e_presbitero: bruto?.e_presbitero === true,
    vinculos: bruto?.congregacoes ?? [],
    regioes: bruto?.regioes ?? [],
    cargos: bruto?.cargos ?? [],
  };
}

/** Presbítero e pastores precisam da verificação em 2 etapas. */
export const exigeDuasEtapas = (a: Acesso) =>
  a.e_presbitero || a.regioes.length > 0 || a.vinculos.some((v) => v.papel === 'pastor');

const gerencia = (p: Papel) => p === 'pastor' || p === 'secretario';

export const eGestor = (a: Acesso) =>
  a.e_presbitero || a.regioes.length > 0 || a.vinculos.some((v) => gerencia(v.papel));

/** Congregações em que a pessoa pode publicar avisos, cultos e escalas. */
export async function congregacoesQueAdministra(a: Acesso): Promise<Congregacao[]> {
  const todas = dados(await supabase().from('congregacoes').select('*').order('nome')) as Congregacao[];
  if (a.e_presbitero) return todas;
  const minhas = new Set(a.vinculos.filter((v) => gerencia(v.papel)).map((v) => v.congregacao_id));
  const regioes = new Set(a.regioes.map((r) => r.regiao_id));
  return todas.filter((c) => minhas.has(c.id) || (c.regiao_id && regioes.has(c.regiao_id)));
}

/** Quem vê o menu "Atas". Só presbítero e autor leem cada ata: quem filtra é o banco. */
export const usaAtas = (a: Acesso) => a.e_presbitero || a.vinculos.some((v) => v.papel === 'secretario');

export function descreverAcesso(a: Acesso): string[] {
  return [
    ...(a.e_presbitero ? ['Presbítero'] : []),
    ...a.regioes.map((r) => `Pastor da região ${r.regiao_nome}`),
    ...a.vinculos.filter((v) => v.papel !== 'presbitero').map((v) => `${PAPEIS[v.papel] ?? v.papel} · ${v.congregacao_nome}`),
  ];
}
