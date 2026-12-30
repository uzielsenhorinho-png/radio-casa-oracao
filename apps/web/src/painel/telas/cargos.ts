import type { Desenhar } from '../iniciar';
import { congregacoesQueAdministra } from '../acesso';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { abrirJanela, avisar, opcional, texto } from '../ui';

interface Cargo { id: string; nome: string; descricao: string | null; ativo: boolean }

/** O que está na tela; mantido ao recarregar depois de salvar. */
let modelos = false;
let escolhida = '';

export const cargos: Desenhar = async ({ acesso, alvo, topo, recarregar }) => {
  const sb = supabase();
  // Modelos são só do presbítero (o banco também recusa os demais).
  const vendoModelos = acesso.e_presbitero && modelos;
  const congs = vendoModelos ? [] : await congregacoesQueAdministra(acesso);
  if (!congs.some((c) => c.id === escolhida)) escolhida = congs[0]?.id ?? '';

  const abas = acesso.e_presbitero && h('div', { class: 'abas', role: 'group', 'aria-label': 'Lista de cargos' },
    ([['Por congregação', false], ['Modelos', true]] as const).map(([rotulo, valor]) =>
      h('button', { type: 'button', 'aria-pressed': String(vendoModelos === valor), onclick: () => { modelos = valor; avisar(''); void recarregar(); } }, rotulo)));
  const mostrar = (...partes: (Node | false)[]) => alvo.replaceChildren(...[abas, ...partes].filter((p): p is Node => p !== false));

  if (!vendoModelos && !escolhida) return mostrar(vazio('Nenhuma congregação', 'Os cargos aparecem quando houver uma congregação aos seus cuidados.'));

  const tabela = vendoModelos ? 'cargos_modelo' : 'cargos';
  const consulta = sb.from(tabela).select('id, nome, descricao, ativo');
  const lista = dados(await (vendoModelos ? consulta : consulta.eq('congregacao_id', escolhida)).order('nome')) as Cargo[];
  const coisa = vendoModelos ? 'modelo' : 'cargo';
  const onde = congs.find((c) => c.id === escolhida)?.nome ?? '';

  const editar = (c?: Cargo) => abrirJanela({
    titulo: c ? `Editar ${coisa}` : vendoModelos ? 'Novo modelo' : `Novo cargo em ${onde}`,
    botao: 'Salvar',
    campos: [
      campo('Nome do cargo', h('input', { name: 'nome', required: true, value: c?.nome ?? '' })),
      campo('Descrição (opcional)', h('textarea', { name: 'descricao', rows: 3, value: c?.descricao ?? '' })),
      marcacao('ativo', 's', vendoModelos ? 'Incluir nas congregações novas' : 'Cargo em uso', c?.ativo ?? true),
    ],
    async enviar(f) {
      const registro = { nome: texto(f, 'nome'), descricao: opcional(f, 'descricao'), ativo: f.has('ativo') };
      if (c) alterou(await sb.from(tabela).update(registro).eq('id', c.id).select('id'));
      else if (vendoModelos) dados(await sb.from('cargos_modelo').insert(registro));
      else dados(await sb.from('cargos').insert({ ...registro, congregacao_id: escolhida }));
      await recarregar(vendoModelos ? 'Modelo salvo.' : 'Cargo salvo.');
    },
  });

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, `Novo ${coisa}`));

  const seletor = !vendoModelos && h('select', { value: escolhida, onchange: () => { escolhida = (seletor as HTMLSelectElement).value; avisar(''); void recarregar(); } },
    opcoes(congs.map((c) => ({ valor: c.id, rotulo: c.nome }))));
  const cabeca = seletor
    ? h('div', { class: 'filtro' }, campo('Congregação', seletor))
    : h('p', { class: 'nota' }, h('strong', {}, 'Os modelos são a lista inicial de cada congregação nova. '),
        'Mudar um modelo não altera as listas que já existem.');

  if (!lista.length) {
    return mostrar(cabeca, vazio(vendoModelos ? 'Nenhum modelo' : 'Nenhum cargo',
      vendoModelos ? 'Cadastre os cargos que toda congregação nova deve receber.' : 'Cadastre os cargos desta congregação, como portaria ou louvor.'));
  }

  mostrar(cabeca, h('ul', { class: 'lista' }, lista.map((c) =>
    h('li', { class: 'pessoa' },
      h('div', {},
        h('h2', {}, c.nome),
        c.descricao && h('p', { class: 'suave' }, c.descricao),
        !c.ativo && h('p', { class: 'etiquetas' }, selo(vendoModelos ? 'Não vai para congregações novas' : 'Fora de uso', 'erro'))),
      h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${c.nome}`, onclick: () => editar(c) }, 'Editar')))));
};
