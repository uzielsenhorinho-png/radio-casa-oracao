import type { Desenhar } from '../iniciar';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, selo, vazio } from '../dom';
import { abrirJanela, opcional, texto } from '../ui';

interface Cargo { id: string; nome: string; descricao: string | null; ativo: boolean }

export const cargos: Desenhar = async ({ alvo, topo, recarregar }) => {
  const sb = supabase();
  const lista = dados(await sb.from('cargos').select('id, nome, descricao, ativo').order('nome')) as Cargo[];

  const editar = (c?: Cargo) => abrirJanela({
    titulo: c ? 'Editar cargo' : 'Novo cargo',
    botao: 'Salvar',
    campos: [
      campo('Nome do cargo', h('input', { name: 'nome', required: true, value: c?.nome ?? '' })),
      campo('Descrição (opcional)', h('textarea', { name: 'descricao', rows: 3, value: c?.descricao ?? '' })),
      marcacao('ativo', 's', 'Cargo em uso', c?.ativo ?? true),
    ],
    async enviar(f) {
      const registro = { nome: texto(f, 'nome'), descricao: opcional(f, 'descricao'), ativo: f.has('ativo') };
      if (c) alterou(await sb.from('cargos').update(registro).eq('id', c.id).select('id'));
      else dados(await sb.from('cargos').insert(registro));
      await recarregar('Cargo salvo.');
    },
  });

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Novo cargo'));
  if (!lista.length) return alvo.replaceChildren(vazio('Nenhum cargo', 'Cadastre as funções usadas na igreja, como portaria ou louvor.'));

  alvo.replaceChildren(h('ul', { class: 'lista' }, lista.map((c) =>
    h('li', { class: 'pessoa' },
      h('div', {},
        h('h2', {}, c.nome),
        c.descricao && h('p', { class: 'suave' }, c.descricao),
        !c.ativo && h('p', { class: 'etiquetas' }, selo('Fora de uso', 'erro'))),
      h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${c.nome}`, onclick: () => editar(c) }, 'Editar')))));
};
