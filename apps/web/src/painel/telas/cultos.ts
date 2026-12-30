import type { Desenhar } from '../iniciar';
import { congregacoesQueAdministra } from '../acesso';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { DIAS, abrirJanela, acao, data, hora, opcional, texto } from '../ui';

interface Culto { id: string; congregacao_id: string | null; titulo: string; descricao: string | null; dia_semana: number | null; data: string | null; hora: string; publico: boolean }

export const cultos: Desenhar = async ({ acesso, alvo, topo, recarregar }) => {
  const sb = supabase();
  const [todos, minhas] = await Promise.all([
    sb.from('cultos').select('id, congregacao_id, titulo, descricao, dia_semana, data, hora, publico').order('dia_semana').order('data').order('hora').then((r) => dados(r) as Culto[]),
    congregacoesQueAdministra(acesso),
  ]);
  const nome = new Map(minhas.map((c) => [c.id, c.nome]));
  // Só o que a pessoa administra (e os gerais, que só o presbítero muda).
  const lista = todos.filter((c) => !c.congregacao_id || nome.has(c.congregacao_id));
  const onde = [
    ...(acesso.e_presbitero ? [{ valor: '', rotulo: 'Todas as congregações' }] : []),
    ...minhas.map((c) => ({ valor: c.id, rotulo: c.nome })),
  ];

  const editar = (c?: Culto) => {
    const dia = campo('Dia da semana', h('select', { name: 'dia_semana', value: String(c?.dia_semana ?? 0) }, opcoes(DIAS.map((d, i) => ({ valor: String(i), rotulo: d })))));
    const quando = campo('Data', h('input', { name: 'data', type: 'date', value: c?.data ?? '' }));
    const tipo = h('select', { name: 'tipo', value: c?.data ? 'data' : 'semanal' }, opcoes([{ valor: 'semanal', rotulo: 'Toda semana' }, { valor: 'data', rotulo: 'Em um único dia' }]));
    const ajustar = () => {
      dia.hidden = tipo.value === 'data';
      quando.hidden = !dia.hidden;
      quando.querySelector('input')!.required = !quando.hidden;
    };
    tipo.addEventListener('change', ajustar);
    ajustar();
    abrirJanela({
      titulo: c ? 'Editar culto ou evento' : 'Novo culto ou evento',
      botao: 'Salvar',
      campos: [
        campo('Congregação', h('select', { name: 'congregacao_id', value: c?.congregacao_id ?? onde[0]?.valor ?? '' }, opcoes(onde))),
        campo('Nome do culto ou evento', h('input', { name: 'titulo', required: true, value: c?.titulo ?? '' })),
        campo('Quando acontece?', tipo), dia, quando,
        campo('Horário', h('input', { name: 'hora', type: 'time', required: true, value: c?.hora.slice(0, 5) ?? '' })),
        campo('Descrição (opcional)', h('textarea', { name: 'descricao', rows: 3, value: c?.descricao ?? '' })),
        marcacao('publico', 's', 'Mostrar no site', c?.publico),
      ],
      async enviar(f) {
        const unico = texto(f, 'tipo') === 'data';
        const registro = {
          congregacao_id: texto(f, 'congregacao_id') || null, titulo: texto(f, 'titulo'), descricao: opcional(f, 'descricao'),
          dia_semana: unico ? null : Number(texto(f, 'dia_semana')), data: unico ? texto(f, 'data') : null,
          hora: texto(f, 'hora'), publico: f.has('publico'),
        };
        if (c) alterou(await sb.from('cultos').update(registro).eq('id', c.id).select('id'));
        else dados(await sb.from('cultos').insert(registro));
        await recarregar('Salvo na agenda.');
      },
    });
  };

  if (onde.length) topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Novo culto ou evento'));
  if (!lista.length) return alvo.replaceChildren(vazio('A agenda está vazia', 'Toque em “Novo culto ou evento” para cadastrar os cultos da semana e os eventos com data.'));

  alvo.replaceChildren(h('ul', { class: 'grade' }, lista.map((c) =>
    h('li', { class: 'cartao' },
      h('p', { class: 'olho' }, `${c.data ? data(c.data) : DIAS[c.dia_semana ?? 0]} · ${hora(c.hora)}`),
      h('h2', {}, c.titulo),
      h('p', { class: 'suave' }, c.congregacao_id ? nome.get(c.congregacao_id) ?? '' : 'Todas as congregações'),
      c.descricao && h('p', { class: 'corrido' }, c.descricao),
      h('p', { class: 'etiquetas' }, selo(c.publico ? 'Aparece no site' : 'Só na área restrita')),
      (c.congregacao_id || acesso.e_presbitero) && h('div', { class: 'acoes' },
        h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${c.titulo}`, onclick: () => editar(c) }, 'Editar'),
        acao('Apagar', async () => {
          alterou(await sb.from('cultos').delete().eq('id', c.id).select('id'));
          await recarregar('Apagado da agenda.');
        }, { classe: 'mini perigo', confirmar: `Apagar “${c.titulo}”?`, descricao: `Apagar ${c.titulo}` }))))));
};
