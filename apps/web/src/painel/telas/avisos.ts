import type { Desenhar } from '../iniciar';
import { PAPEIS, congregacoesQueAdministra, eGestor, type Papel } from '../acesso';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { abrirJanela, acao, texto } from '../ui';

interface Aviso { id: string; congregacao_id: string | null; titulo: string; texto: string; destinatarios: Papel[] | null; publico: boolean; criado_em: string }
const QUANDO = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'long' });

export const avisos: Desenhar = async ({ acesso, alvo, topo, recarregar }) => {
  const sb = supabase();
  const gestor = eGestor(acesso);
  const [lista, minhas] = await Promise.all([
    sb.from('avisos').select('id, congregacao_id, titulo, texto, destinatarios, publico, criado_em').order('criado_em', { ascending: false }).limit(100).then((r) => dados(r) as Aviso[]),
    gestor ? congregacoesQueAdministra(acesso) : Promise.resolve([]),
  ]);
  const nome = new Map<string, string>([...acesso.vinculos.map((v) => [v.congregacao_id, v.congregacao_nome] as const), ...minhas.map((c) => [c.id, c.nome] as const)]);
  const onde = [
    ...(acesso.e_presbitero ? [{ valor: '', rotulo: 'Todas as congregações' }] : []),
    ...minhas.map((c) => ({ valor: c.id, rotulo: c.nome })),
  ];
  const podeMudar = (a: Aviso) => acesso.e_presbitero || (gestor && minhas.some((c) => c.id === a.congregacao_id));

  const editar = (a?: Aviso) => abrirJanela({
    titulo: a ? 'Editar aviso' : 'Novo aviso',
    botao: a ? 'Salvar alterações' : 'Publicar aviso',
    campos: [
      campo('Para qual congregação?', h('select', { name: 'congregacao_id', value: a?.congregacao_id ?? onde[0]?.valor ?? '' }, opcoes(onde))),
      campo('Título', h('input', { name: 'titulo', required: true, maxlength: 120, value: a?.titulo ?? '' })),
      campo('Mensagem', h('textarea', { name: 'texto', required: true, rows: 5, value: a?.texto ?? '' })),
      h('fieldset', { class: 'grupo' }, h('legend', {}, 'Quem deve receber?'),
        h('p', { class: 'dica' }, 'Se nada for marcado, todos recebem.'),
        (Object.keys(PAPEIS) as Papel[]).map((p) => marcacao('papel', p, PAPEIS[p], a?.destinatarios?.includes(p)))),
      marcacao('publico', 's', 'Mostrar também no site (qualquer pessoa poderá ler)', a?.publico),
    ],
    async enviar(f) {
      const registro = {
        congregacao_id: texto(f, 'congregacao_id') || null, titulo: texto(f, 'titulo'), texto: texto(f, 'texto'),
        destinatarios: f.getAll('papel').map(String), publico: f.has('publico'),
      };
      if (a) alterou(await sb.from('avisos').update(registro).eq('id', a.id).select('id'));
      else dados(await sb.from('avisos').insert(registro));
      await recarregar(a ? 'Aviso atualizado.' : 'Aviso publicado.');
    },
  });

  if (gestor && onde.length) topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Novo aviso'));
  if (!lista.length) return alvo.replaceChildren(vazio('Nenhum aviso por enquanto', 'Quando houver um recado para você, ele aparecerá aqui.'));

  alvo.replaceChildren(h('ul', { class: 'lista' }, lista.map((a) =>
    h('li', { class: 'cartao' },
      h('p', { class: 'olho' }, `${QUANDO.format(new Date(a.criado_em))} · ${a.congregacao_id ? nome.get(a.congregacao_id) ?? 'Congregação' : 'Todas as congregações'}`),
      h('h2', {}, a.titulo),
      h('p', { class: 'corrido' }, a.texto),
      podeMudar(a) && h('p', { class: 'etiquetas' },
        selo(a.destinatarios?.length ? a.destinatarios.map((p) => PAPEIS[p] ?? p).join(', ') : 'Todos'),
        a.publico && selo('Aparece no site', 'alerta')),
      podeMudar(a) && h('div', { class: 'acoes' },
        h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${a.titulo}`, onclick: () => editar(a) }, 'Editar'),
        acao('Apagar', async () => {
          alterou(await sb.from('avisos').delete().eq('id', a.id).select('id'));
          await recarregar('Aviso apagado.');
        }, { classe: 'mini perigo', confirmar: `Apagar o aviso “${a.titulo}”?`, descricao: `Apagar ${a.titulo}` }))))));
};
