import type { Desenhar } from '../iniciar';
import { PAPEIS, congregacoesQueAdministra, type Papel } from '../acesso';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, opcoes, selo, vazio } from '../dom';
import { abrirJanela, acao, data, hojeIso, hora, opcional, texto } from '../ui';

interface Participante { id: string; escala_id: string; perfil_id: string; funcao: string | null; confirmacao: 'pendente' | 'confirmado' | 'recusado' }
interface Escala { id: string; congregacao_id: string; titulo: string; data: string; hora: string | null; local: string | null; observacao: string | null; escala_participantes: Participante[] }
interface Membro { perfil_id: string; papel: Papel; congregacao_id: string; perfis: { nome: string; ativo: boolean } | null }

export const SITUACAO = {
  pendente: ['Aguardando resposta', 'alerta'],
  confirmado: ['Confirmado', 'ok'],
  recusado: ['Não poderá ir', 'erro'],
} as const;

let passadas = false;
/** Acima disto, a lista de pessoas fica recolhida. */
const VISIVEIS = 8;

/** Listas grandes mostram as primeiras pessoas e um botão para ver o resto. */
function recolher(lista: HTMLUListElement) {
  const resto = [...lista.children].slice(VISIVEIS) as HTMLElement[];
  if (!resto.length) return lista;
  for (const li of resto) li.hidden = true;
  const botao = h('button', { type: 'button', class: 'mini' }, `Ver todas as ${lista.children.length.toLocaleString('pt-BR')} pessoas`);
  botao.addEventListener('click', () => {
    for (const li of resto) li.hidden = false;
    botao.parentElement!.remove();
  });
  lista.append(h('li', { class: 'ver-mais' }, botao));
  return lista;
}

export const escalas: Desenhar = async (ctx) => {
  const { acesso, alvo, topo, recarregar } = ctx;
  const sb = supabase();
  const minhas = await congregacoesQueAdministra(acesso);
  const ids = minhas.map((c) => c.id);
  if (!ids.length) return alvo.replaceChildren(vazio('Nenhuma congregação', 'Ainda não há uma congregação para organizar escalas.'));

  const consulta = sb.from('escalas')
    .select('id, congregacao_id, titulo, data, hora, local, observacao, escala_participantes(id, escala_id, perfil_id, funcao, confirmacao)')
    .in('congregacao_id', ids).order('data', { ascending: !passadas }).limit(60);
  const [lista, membros] = await Promise.all([
    (passadas ? consulta.lt('data', hojeIso()) : consulta.gte('data', hojeIso())).then((r) => dados(r) as unknown as Escala[]),
    sb.from('vinculos').select('perfil_id, papel, congregacao_id, perfis(nome, ativo)').in('congregacao_id', ids).then((r) => dados(r) as unknown as Membro[]),
  ]);
  const nomeCong = new Map(minhas.map((c) => [c.id, c.nome]));
  const nome = new Map(membros.map((m) => [m.perfil_id, m.perfis?.nome ?? 'Sem nome']));

  const editar = (e?: Escala) => abrirJanela({
    titulo: e ? 'Editar escala' : 'Nova escala',
    botao: 'Salvar',
    campos: [
      campo('Congregação', h('select', { name: 'congregacao_id', value: e?.congregacao_id ?? ids[0]!, disabled: Boolean(e) }, opcoes(minhas.map((c) => ({ valor: c.id, rotulo: c.nome }))))),
      campo('Nome da escala', h('input', { name: 'titulo', required: true, placeholder: 'Ex.: Portaria do culto de domingo', value: e?.titulo ?? '' })),
      campo('Data', h('input', { name: 'data', type: 'date', required: true, value: e?.data ?? '' })),
      campo('Horário', h('input', { name: 'hora', type: 'time', value: e?.hora?.slice(0, 5) ?? '' })),
      campo('Local', h('input', { name: 'local', value: e?.local ?? '' })),
      campo('Orientações (opcional)', h('textarea', { name: 'observacao', rows: 3, value: e?.observacao ?? '' })),
    ],
    async enviar(f) {
      const registro = { titulo: texto(f, 'titulo'), data: texto(f, 'data'), hora: opcional(f, 'hora'), local: opcional(f, 'local'), observacao: opcional(f, 'observacao') };
      if (e) alterou(await sb.from('escalas').update(registro).eq('id', e.id).select('id'));
      else dados(await sb.from('escalas').insert({ ...registro, congregacao_id: texto(f, 'congregacao_id') || ids[0] }));
      // A lista volta para as próximas escalas, onde a nova aparece.
      if (!e) passadas = false;
      await recarregar('Escala salva.');
    },
  });

  const adicionar = (e: Escala) => {
    const ja = new Set(e.escala_participantes.map((p) => p.perfil_id));
    const funcoes = new Map<string, string[]>();
    for (const m of membros) {
      if (m.congregacao_id !== e.congregacao_id || ja.has(m.perfil_id) || m.perfis?.ativo === false) continue;
      funcoes.set(m.perfil_id, [...(funcoes.get(m.perfil_id) ?? []), PAPEIS[m.papel] ?? m.papel]);
    }
    const livres = [...funcoes].map(([id, f]) => ({ valor: id, rotulo: `${nome.get(id)} — ${f.join(', ')}` })).sort((a, b) => a.rotulo.localeCompare(b.rotulo, 'pt-BR'));
    abrirJanela({
      titulo: 'Adicionar à escala',
      botao: 'Adicionar',
      campos: [
        campo('Pessoa', h('select', { name: 'perfil_id', required: true }, opcoes([{ valor: '', rotulo: livres.length ? 'Escolha…' : 'Todos já estão nesta escala' }, ...livres]))),
        campo('O que a pessoa vai fazer? (opcional)', h('input', { name: 'funcao', placeholder: 'Ex.: Portaria' })),
      ],
      async enviar(f) {
        dados(await sb.from('escala_participantes').insert({ escala_id: e.id, perfil_id: texto(f, 'perfil_id'), funcao: opcional(f, 'funcao') }));
        await recarregar('Pessoa adicionada à escala.');
      },
    });
  };

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Nova escala'));
  const abas = h('div', { class: 'abas', role: 'group', 'aria-label': 'Período' },
    ([['Próximas', false], ['Anteriores', true]] as const).map(([rotulo, valor]) =>
      h('button', { type: 'button', 'aria-pressed': String(passadas === valor), onclick: () => { passadas = valor; void recarregar(); } }, rotulo)));

  if (!lista.length) {
    alvo.replaceChildren(abas, vazio(passadas ? 'Nenhuma escala anterior' : 'Nenhuma escala marcada', passadas ? 'As escalas que já passaram aparecem aqui.' : 'Toque em “Nova escala” para criar a primeira e adicionar quem vai servir.'));
    return;
  }

  alvo.replaceChildren(abas, h('ul', { class: 'lista' }, lista.map((e) => {
    const partes = e.escala_participantes;
    const conta = (s: Participante['confirmacao']) => partes.filter((p) => p.confirmacao === s).length;
    return h('li', { class: 'cartao escala' },
      h('div', { class: 'escala-dados' },
        h('p', { class: 'olho' }, [data(e.data), hora(e.hora)].filter(Boolean).join(' · ')),
        h('h2', {}, e.titulo),
        h('p', { class: 'suave' }, [nomeCong.get(e.congregacao_id), e.local].filter(Boolean).join(' · ')),
        e.observacao && h('p', { class: 'corrido' }, e.observacao),
        partes.length > 0 && h('p', { class: 'etiquetas' },
          conta('confirmado') > 0 && selo(`${conta('confirmado').toLocaleString('pt-BR')} ${conta('confirmado') === 1 ? 'confirmado' : 'confirmados'}`, 'ok'),
          conta('pendente') > 0 && selo(`${conta('pendente').toLocaleString('pt-BR')} aguardando resposta`, 'alerta'),
          conta('recusado') > 0 && selo(`${conta('recusado').toLocaleString('pt-BR')} ${conta('recusado') === 1 ? 'não poderá ir' : 'não poderão ir'}`, 'erro')),
        h('div', { class: 'acoes' },
          h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${e.titulo}`, onclick: () => editar(e) }, 'Editar'),
          acao('Apagar', async () => {
            alterou(await sb.from('escalas').delete().eq('id', e.id).select('id'));
            await recarregar('Escala apagada.');
          }, { classe: 'mini perigo', confirmar: `Apagar a escala “${e.titulo}”?`, descricao: `Apagar ${e.titulo}` }))),
      h('div', { class: 'escala-gente' },
        h('h3', {}, 'Quem vai servir'),
        partes.length
          ? recolher(h('ul', { class: 'linhas' }, partes.map((p) => {
              const quem = nome.get(p.perfil_id) ?? 'Pessoa de outra congregação';
              const [rotulo, tipo] = SITUACAO[p.confirmacao];
              return h('li', {},
                h('span', {}, h('strong', { dir: 'auto' }, quem), p.funcao && h('span', { class: 'suave' }, ` · ${p.funcao}`)),
                selo(rotulo, tipo),
                acao('Retirar', async () => {
                  alterou(await sb.from('escala_participantes').delete().eq('id', p.id).select('id'));
                  await recarregar('Pessoa retirada da escala.');
                }, { confirmar: `Retirar ${quem} desta escala?`, descricao: `Retirar ${quem}` }));
            })))
          : h('p', { class: 'suave' }, 'Ainda não há ninguém nesta escala.'),
        h('button', { type: 'button', class: 'mini', onclick: () => adicionar(e) }, 'Adicionar pessoa')));
  })));
};
