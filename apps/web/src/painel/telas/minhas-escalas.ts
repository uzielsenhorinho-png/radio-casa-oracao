import type { Desenhar } from '../iniciar';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { h, selo, vazio } from '../dom';
import { acao, data, hojeIso, hora } from '../ui';
import { SITUACAO } from './escalas';

interface Minha {
  id: string;
  funcao: string | null;
  confirmacao: keyof typeof SITUACAO;
  escalas: { titulo: string; data: string; hora: string | null; local: string | null; observacao: string | null; congregacao_id: string } | null;
}

export const minhasEscalas: Desenhar = async ({ acesso, alvo, recarregar }) => {
  const sb = supabase();
  const todas = dados(await sb.from('escala_participantes')
    .select('id, funcao, confirmacao, escalas(titulo, data, hora, local, observacao, congregacao_id)')
    .eq('perfil_id', acesso.id)) as unknown as Minha[];
  const lista = todas.filter((m) => m.escalas && m.escalas.data >= hojeIso()).sort((a, b) => a.escalas!.data.localeCompare(b.escalas!.data));
  const nomeCong = new Map(acesso.vinculos.map((v) => [v.congregacao_id, v.congregacao_nome]));

  if (!lista.length) return alvo.replaceChildren(vazio('Nenhuma escala por enquanto', 'Quando chegar a sua vez de servir, a data aparecerá aqui para você confirmar.'));

  const responder = (m: Minha, confirmacao: 'confirmado' | 'recusado') => async () => {
    alterou(await sb.from('escala_participantes').update({ confirmacao }).eq('id', m.id).select('id'));
    await recarregar(confirmacao === 'confirmado' ? 'Presença confirmada. Obrigado por servir!' : 'Resposta enviada: você não poderá ir.');
  };

  alvo.replaceChildren(h('ul', { class: 'lista estreita' }, lista.map((m) => {
    const e = m.escalas!;
    const [rotulo, tipo] = SITUACAO[m.confirmacao];
    return h('li', { class: 'cartao' },
      h('p', { class: 'olho' }, [data(e.data), hora(e.hora)].filter(Boolean).join(' · ')),
      h('h2', {}, e.titulo),
      h('p', { class: 'suave' }, [nomeCong.get(e.congregacao_id), e.local].filter(Boolean).join(' · ')),
      m.funcao && h('p', {}, 'Sua função: ', h('strong', {}, m.funcao)),
      e.observacao && h('p', { class: 'corrido' }, e.observacao),
      h('p', { class: 'etiquetas' }, selo(rotulo, tipo)),
      h('div', { class: 'responder', role: 'group', 'aria-label': `Sua resposta para ${e.titulo}` },
        acao('Vou servir', responder(m, 'confirmado'), { classe: 'resposta sim', pressionado: m.confirmacao === 'confirmado' }),
        acao('Não poderei ir', responder(m, 'recusado'), { classe: 'resposta nao', pressionado: m.confirmacao === 'recusado' })));
  })));
};
