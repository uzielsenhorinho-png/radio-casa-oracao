/** Telas do painel e quem vê cada uma. Usado no menu, no início e na proteção das páginas. */
import { caminho } from '../lib/caminho';
import { eGestor, usaAtas, type Acesso } from './acesso';

export interface Tela { id: string; href: string; nome: string; resumo: string; icone: string; ve: (a: Acesso) => boolean }

/** O que é da própria pessoa; o resto é organização da igreja. */
export const PESSOAL = ['inicio', 'minhas-escalas', 'avisos', 'atas'];

const todos = () => true;
const presbitero = (a: Acesso) => a.e_presbitero;

export const TELAS: Tela[] = [
  { id: 'inicio', href: caminho('/painel/'), nome: 'Início', resumo: '', icone: 'M5 21V10a7 7 0 0 1 14 0v11M3 21h18M15 14v.01', ve: todos },
  { id: 'minhas-escalas', href: caminho('/painel/minhas-escalas/'), nome: 'Minhas escalas', resumo: 'Veja quando você vai servir e confirme.', icone: 'M5 5h14v15H5zM5 10h14M9 3v4M15 3v4M9 15l2 2 4-4', ve: todos },
  { id: 'avisos', href: caminho('/painel/avisos/'), nome: 'Avisos', resumo: 'Recados para você e para a sua congregação.', icone: 'M4 10v4l12 5V5zM16 9a3 3 0 0 1 0 6M7 15v5h3v-4', ve: todos },
  { id: 'atas', href: caminho('/painel/atas/'), nome: 'Atas', resumo: 'Registros das reuniões e fotos do papel assinado.', icone: 'M7 4H5v17h14V4h-2M9 3h6v4H9zM9 12h6M9 16h4', ve: usaAtas },
  { id: 'escalas', href: caminho('/painel/escalas/'), nome: 'Escalas', resumo: 'Organize quem serve e acompanhe as respostas.', icone: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3 20c0-3 3-5 6-5s6 2 6 5M16 5h5M16 9h5M17 13h4', ve: eGestor },
  { id: 'cultos', href: caminho('/painel/cultos/'), nome: 'Cultos', resumo: 'Dias e horários dos cultos e eventos.', icone: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2', ve: eGestor },
  { id: 'congregacoes', href: caminho('/painel/congregacoes/'), nome: 'Congregações', resumo: 'Endereços, regiões e o que aparece no site.', icone: 'M3 21h18M5 21V9l7-5 7 5v12M10 21v-5a2 2 0 0 1 4 0v5', ve: presbitero },
  { id: 'regioes', href: caminho('/painel/regioes/'), nome: 'Regiões', resumo: 'Grupos de congregações e o pastor de cada um.', icone: 'M12 21s7-6 7-11a7 7 0 0 0-14 0c0 5 7 11 7 11zM12 12a2 2 0 1 0 0-4 2 2 0 0 0 0 4z', ve: presbitero },
  { id: 'pessoas', href: caminho('/painel/pessoas/'), nome: 'Pessoas', resumo: 'Convide pessoas e escolha os cargos de cada uma.', icone: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3 20c0-3 3-5 6-5s6 2 6 5M17 8v6M14 11h6', ve: presbitero },
  { id: 'cargos', href: caminho('/painel/cargos/'), nome: 'Cargos', resumo: 'Portaria, louvor e outros cargos.', icone: 'M4 8h16v12H4zM9 8V5h6v3M4 13h16', ve: eGestor },
  { id: 'auditoria', href: caminho('/painel/auditoria/'), nome: 'Histórico', resumo: 'Quem alterou o quê, e quando.', icone: 'M6 3h9l4 4v14H6zM14 3v5h5M9 12h7M9 16h7', ve: presbitero },
];

export function icone(caminho: string) {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  const atributos = { viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': '1.8', 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true' };
  for (const [n, v] of Object.entries(atributos)) svg.setAttribute(n, v);
  const p = document.createElementNS(ns, 'path');
  p.setAttribute('d', caminho);
  svg.append(p);
  return svg;
}
