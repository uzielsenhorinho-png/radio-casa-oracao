import type { Desenhar } from '../iniciar';
import type { Congregacao } from '../acesso';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { abrirJanela, opcional, texto } from '../ui';

export const congregacoes: Desenhar = async ({ alvo, topo, recarregar }) => {
  const sb = supabase();
  const [lista, regioes] = await Promise.all([
    sb.from('congregacoes').select('*').order('nome').then((r) => dados(r) as Congregacao[]),
    sb.from('regioes').select('id, nome, ativa').order('nome').then((r) => dados(r) as { id: string; nome: string; ativa: boolean }[]),
  ]);
  const nomeRegiao = new Map(regioes.map((r) => [r.id, r.nome]));

  const editar = (c?: Congregacao) => abrirJanela({
    titulo: c ? 'Editar congregação' : 'Nova congregação',
    botao: 'Salvar',
    campos: [
      campo('Nome', h('input', { name: 'nome', required: true, value: c?.nome ?? '' })),
      campo('Cidade', h('input', { name: 'cidade', required: true, value: c?.cidade ?? '' })),
      campo('Endereço', h('input', { name: 'endereco', value: c?.endereco ?? '' })),
      campo('Região', h('select', { name: 'regiao_id', value: c?.regiao_id ?? '' },
        opcoes([{ valor: '', rotulo: 'Sem região' }, ...regioes.filter((r) => r.ativa || r.id === c?.regiao_id).map((r) => ({ valor: r.id, rotulo: r.nome }))]))),
      marcacao('sede', 's', 'Esta é a sede', c?.sede),
      marcacao('ativa', 's', 'Em funcionamento', c?.ativa ?? true),
      marcacao('publicada', 's', 'Mostrar no site', c?.publicada),
    ],
    async enviar(f) {
      const registro = {
        nome: texto(f, 'nome'), cidade: texto(f, 'cidade'), endereco: opcional(f, 'endereco'), regiao_id: opcional(f, 'regiao_id'),
        sede: f.has('sede'), ativa: f.has('ativa'), publicada: f.has('publicada'),
      };
      if (c) alterou(await sb.from('congregacoes').update(registro).eq('id', c.id).select('id'));
      else dados(await sb.from('congregacoes').insert(registro));
      await recarregar('Congregação salva.');
    },
  });

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Nova congregação'));
  if (!lista.length) return alvo.replaceChildren(vazio('Nenhuma congregação', 'Comece cadastrando a sede e depois as outras congregações.'));

  alvo.replaceChildren(h('ul', { class: 'grade' }, lista.map((c) =>
    h('li', { class: 'cartao' },
      h('p', { class: 'olho' }, c.cidade),
      h('h2', {}, c.nome),
      h('p', { class: 'suave' }, c.endereco || 'Endereço não informado'),
      h('p', { class: 'etiquetas' },
        c.sede && selo('Sede', 'alerta'),
        selo(c.ativa ? 'Ativa' : 'Inativa', c.ativa ? 'ok' : 'erro'),
        selo(c.publicada ? 'Aparece no site' : 'Não aparece no site'),
        selo((c.regiao_id && nomeRegiao.get(c.regiao_id)) || 'Sem região')),
      h('div', { class: 'acoes' },
        h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${c.nome}`, onclick: () => editar(c) }, 'Editar'))))));
};
