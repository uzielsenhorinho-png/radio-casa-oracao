/** Atas de reunião: lista, edição e leitura. Só o presbítero e o autor de cada ata a veem (o banco filtra). */
import type { Contexto, Desenhar } from '../iniciar';
import type { Congregacao } from '../acesso';
import { supabase } from '../supabase';
import { ErroAmigavel, alterou, dados, mensagem } from '../erros';
import { campo, h, opcoes, selo, vazio } from '../dom';
import { acao, avisar, hojeIso, opcional, texto } from '../ui';
import { esvaziarPasta, secaoAnexos } from '../anexos';

interface Ata {
  id: string; congregacao_id: string; titulo: string; tipo: string; data_reuniao: string;
  local: string | null; texto: string | null; participantes: string | null;
  registrada_por: string | null; aprovada: boolean; aprovada_por: string | null; aprovada_em: string | null;
}

const TIPOS = ['Reunião de obreiros', 'Assembleia', 'Reunião de liderança'];
const OUTRA = 'Outra';
const EXTENSO = new Intl.DateTimeFormat('pt-BR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });
const porExtenso = (iso: string) => EXTENSO.format(new Date(iso.length === 10 ? `${iso}T12:00:00Z` : iso));
const simples = (t: string) => t.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
const situacao = (a: Ata) => (a.aprovada ? selo('Aprovada', 'ok') : selo('Rascunho', 'alerta'));

/** Filtros mantidos ao ir e voltar de uma ata. */
let filtroBusca = '';
let filtroCong = '';
/** Há alteração digitada e não salva? */
let sujo = false;
let aberta = '';
let ouvindo = false;

const rota = () => decodeURIComponent(location.hash.slice(1));
/** Vai para uma ata (ou para a lista) e desenha. */
async function ir(ctx: Contexto, para: string, recado?: string) {
  sujo = false;
  // Só entra no histórico ao sair da lista; assim o "voltar" do aparelho volta para ela.
  history[rota() ? 'replaceState' : 'pushState'](null, '', para ? `#${para}` : location.pathname);
  await ctx.recarregar(recado);
  window.scrollTo(0, 0);
}
const podeSair = () => !sujo || window.confirm('Você tem alterações que não foram salvas. Sair assim mesmo?');

export const atas: Desenhar = async (ctx) => {
  if (!ouvindo) {
    ouvindo = true;
    window.addEventListener('beforeunload', (e) => { if (sujo) e.preventDefault(); });
    // Botão "voltar" do aparelho.
    window.addEventListener('popstate', () => {
      if (rota() === aberta) return;
      if (!podeSair()) return history.pushState(null, '', `#${aberta}`);
      sujo = false;
      avisar('');
      void ctx.recarregar();
    });
  }
  aberta = rota();
  sujo = false;

  const sb = supabase();
  const [todas, congs, pessoas] = await Promise.all([
    sb.from('atas').select('*').order('data_reuniao', { ascending: false }).then((r) => dados(r) as Ata[]),
    sb.from('congregacoes').select('*').order('nome').then((r) => dados(r) as Congregacao[]),
    sb.from('perfis').select('id, nome').then((r) => dados(r) as { id: string; nome: string }[]),
  ]);
  const nomeCong = new Map(congs.map((c) => [c.id, c.nome]));
  const nomePessoa = new Map(pessoas.map((p) => [p.id, p.nome]));
  const secretarias = new Set(ctx.acesso.vinculos.filter((v) => v.papel === 'secretario').map((v) => v.congregacao_id));
  const ondeCriar = congs.filter((c) => c.ativa && (ctx.acesso.e_presbitero || secretarias.has(c.id)));

  if (aberta === 'nova' && ondeCriar.length) return formulario(ctx, null, ondeCriar, nomeCong);
  const ata = todas.find((a) => a.id === aberta);
  if (ata) {
    if (ata.aprovada) return leitura(ctx, ata, nomeCong, nomePessoa);
    return formulario(ctx, ata, ondeCriar, nomeCong, nomePessoa);
  }
  if (aberta) {
    history.replaceState(null, '', location.pathname);
    aberta = '';
    avisar('Essa ata não existe mais ou não está no seu acesso.', true);
  }
  lista(ctx, todas, congs, ondeCriar.length > 0, nomeCong);
};

function lista(ctx: Contexto, todas: Ata[], congs: Congregacao[], podeCriar: boolean, nomeCong: Map<string, string>) {
  const { alvo, topo, acesso } = ctx;
  if (podeCriar) topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => void ir(ctx, 'nova') }, 'Nova ata'));
  const quemVe = h('p', { class: 'suave reservado' }, acesso.e_presbitero
    ? 'Cada ata é vista somente por você (presbítero) e por quem a escreveu.'
    : 'Aqui aparecem as atas que você escreveu. Além de você, somente o presbítero pode vê-las.');
  if (!todas.length) return alvo.replaceChildren(quemVe, vazio('Nenhuma ata por enquanto', podeCriar ? 'Use o botão "Nova ata" para registrar a primeira reunião.' : 'Quando houver uma ata sua, ela aparecerá aqui.'));

  const busca = h('input', { type: 'search', placeholder: 'Título ou data (ex.: 12/2026)', value: filtroBusca });
  const comAta = congs.filter((c) => todas.some((a) => a.congregacao_id === c.id));
  if (!comAta.some((c) => c.id === filtroCong)) filtroCong = '';
  const porCong = acesso.e_presbitero
    ? h('select', { value: filtroCong }, opcoes([{ valor: '', rotulo: 'Todas' }, ...comAta.map((c) => ({ valor: c.id, rotulo: c.nome }))]))
    : null;

  const itens = todas.map((a) => {
    const [ano, mes, dia] = a.data_reuniao.split('-');
    const li = h('li', {},
      h('a', { class: 'ata-item', href: `#${a.id}` },
        h('time', { class: 'ata-data', datetime: a.data_reuniao, 'aria-label': porExtenso(a.data_reuniao) },
          h('b', {}, dia),
          h('span', {}, new Intl.DateTimeFormat('pt-BR', { month: 'short', timeZone: 'UTC' }).format(new Date(`${a.data_reuniao}T12:00:00Z`)).replace('.', '')),
          h('small', {}, ano)),
        h('span', { class: 'ata-resumo' },
          h('strong', {}, a.titulo),
          h('span', { class: 'suave' }, `${a.tipo} · ${nomeCong.get(a.congregacao_id) ?? 'Congregação'}`)),
        situacao(a)));
    li.querySelector('a')!.addEventListener('click', (e) => {
      if (e.ctrlKey || e.metaKey || e.shiftKey) return;
      e.preventDefault();
      avisar('');
      void ir(ctx, a.id);
    });
    return { li, cong: a.congregacao_id, achar: simples(`${a.titulo} ${porExtenso(a.data_reuniao)} ${dia}/${mes}/${ano} ${a.data_reuniao}`) };
  });

  const nada = h('p', { class: 'suave', role: 'status' });
  const filtrar = () => {
    filtroBusca = busca.value;
    filtroCong = porCong?.value ?? '';
    const q = simples(filtroBusca.trim());
    let visiveis = 0;
    for (const i of itens) {
      i.li.hidden = !i.achar.includes(q) || (!!filtroCong && i.cong !== filtroCong);
      if (!i.li.hidden) visiveis++;
    }
    nada.textContent = visiveis ? '' : 'Nenhuma ata encontrada com essa busca.';
  };
  busca.addEventListener('input', filtrar);
  porCong?.addEventListener('change', filtrar);
  alvo.replaceChildren(quemVe,
    h('div', { class: 'filtros' }, campo('Procurar ata', busca), porCong && campo('Congregação', porCong)),
    h('ul', { class: 'lista' }, itens.map((i) => i.li)),
    nada);
  filtrar();
}

const voltar = (ctx: Contexto) => h('button', { type: 'button', class: 'mini voltar', onclick: () => { if (podeSair()) { avisar(''); void ir(ctx, ''); } } }, '← Todas as atas');

function formulario(ctx: Contexto, ata: Ata | null, ondeCriar: Congregacao[], nomeCong: Map<string, string>, nomePessoa?: Map<string, string>) {
  const sb = supabase();
  const { acesso, alvo } = ctx;
  const tipoConhecido = !ata || TIPOS.includes(ata.tipo);
  const tipo = h('select', { name: 'tipo', required: true, value: ata ? (tipoConhecido ? ata.tipo : OUTRA) : TIPOS[0] },
    opcoes([...TIPOS, OUTRA].map((t) => ({ valor: t, rotulo: t }))));
  const qual = campo('Qual reunião? (opcional)', h('input', { name: 'tipo_outro', maxlength: 80, value: ata && !tipoConhecido && ata.tipo !== OUTRA ? ata.tipo : '' }));
  qual.hidden = tipo.value !== OUTRA && tipoConhecido;
  tipo.addEventListener('change', () => { qual.hidden = tipo.value !== OUTRA; });

  const onde = ata
    ? campo('Congregação', h('input', { value: nomeCong.get(ata.congregacao_id) ?? 'Congregação', readonly: true }))
    : campo('Congregação', h('select', { name: 'congregacao_id', required: true, value: ondeCriar.length === 1 ? ondeCriar[0]!.id : '' },
      opcoes([{ valor: '', rotulo: 'Escolha…' }, ...ondeCriar.map((c) => ({ valor: c.id, rotulo: c.nome }))])));

  const retorno = h('p', { class: 'retorno', role: 'alert' });
  const salvar = h('button', { type: 'submit', class: 'botao' }, ata ? 'Salvar alterações' : 'Salvar e enviar a foto da ata');
  const estado = h('span', { class: 'suave', role: 'status' });
  const grupo = h('fieldset', {},
    onde,
    campo('Título', h('input', { name: 'titulo', required: true, maxlength: 160, value: ata?.titulo ?? '', placeholder: 'Ex.: Reunião de obreiros de dezembro' })),
    h('div', { class: 'dupla' },
      campo('Tipo de reunião', tipo),
      campo('Data da reunião', h('input', { name: 'data_reuniao', type: 'date', required: true, value: ata?.data_reuniao ?? hojeIso() }))),
    qual,
    campo('Local (opcional)', h('input', { name: 'local', maxlength: 160, value: ata?.local ?? '' })),
    campo('Participantes (opcional)', h('textarea', { name: 'participantes', rows: 3, value: ata?.participantes ?? '' }), 'Escreva um nome por linha ou separe por vírgulas.'),
    campo('Texto da ata', h('textarea', { name: 'texto', rows: 14, value: ata?.texto ?? '' }), 'Se preferir, deixe em branco e envie só a foto da ata em papel.'));
  const form = h('form', { class: 'cartao ata-form' },
    grupo, retorno,
    h('div', { class: 'ata-salvar' }, estado, salvar));
  form.addEventListener('input', () => { sujo = true; estado.textContent = 'Há alterações para salvar'; });
  form.addEventListener('submit', async (evento) => {
    evento.preventDefault();
    const f = new FormData(form);
    grupo.disabled = salvar.disabled = true;
    salvar.setAttribute('aria-busy', 'true');
    retorno.textContent = '';
    avisar('');
    try {
      const campos = {
        titulo: texto(f, 'titulo'),
        tipo: texto(f, 'tipo') === OUTRA ? texto(f, 'tipo_outro') || OUTRA : texto(f, 'tipo'),
        data_reuniao: texto(f, 'data_reuniao'),
        local: opcional(f, 'local'), participantes: opcional(f, 'participantes'), texto: opcional(f, 'texto'),
      };
      if (!campos.titulo) throw new ErroAmigavel('Escreva um título para a ata.');
      if (ata) {
        alterou(await sb.from('atas').update(campos).eq('id', ata.id).select('id'));
        Object.assign(ata, campos);
        sujo = false;
        estado.textContent = '';
        avisar('Ata salva.');
        grupo.disabled = salvar.disabled = false;
      } else {
        const id = crypto.randomUUID();
        dados(await sb.from('atas').insert({ id, congregacao_id: texto(f, 'congregacao_id'), ...campos }).select('id'));
        await ir(ctx, id, 'Ata salva. Agora você pode enviar a foto ou o PDF.');
      }
    } catch (erro) {
      retorno.textContent = mensagem(erro);
      grupo.disabled = salvar.disabled = false;
    } finally {
      salvar.removeAttribute('aria-busy');
    }
  });

  if (!ata) {
    alvo.replaceChildren(voltar(ctx), h('h2', { class: 'ata-titulo' }, 'Nova ata'),
      h('div', { class: 'ata-colunas' }, form,
        h('aside', { class: 'cartao anexos-depois' }, h('h2', {}, 'Ata em papel'), h('p', { class: 'suave' }, 'Primeiro salve a ata. Depois aparecerá o botão para enviar a foto ou o PDF.'))));
    return;
  }

  const anexos = secaoAnexos(ata.id, `${ata.congregacao_id}/${ata.id}`, true);
  const autor = ata.registrada_por && nomePessoa?.get(ata.registrada_por);
  const presbitero = acesso.e_presbitero && h('section', { class: 'cartao decisao' },
    h('h2', {}, 'Aprovação do presbítero'),
    h('p', { class: 'suave' }, 'Depois de aprovada, a ata e os arquivos não podem mais ser alterados.'),
    h('div', { class: 'acoes' },
      acao('Aprovar ata', async () => {
        if (sujo) throw new ErroAmigavel('Salve as alterações antes de aprovar a ata.');
        alterou(await sb.from('atas').update({ aprovada: true }).eq('id', ata.id).select('id'));
        await ir(ctx, ata.id, 'Ata aprovada.');
      }, { classe: 'botao', confirmar: `Aprovar "${ata.titulo}"? Depois disso, ninguém poderá alterar o texto nem os arquivos, a não ser que você reabra a ata.` }),
      apagar(ctx, ata)));

  alvo.replaceChildren(voltar(ctx),
    h('h2', { class: 'ata-titulo' }, 'Editar ata ', situacao(ata)),
    h('p', { class: 'suave ata-autor' }, autor ? `Escrita por ${autor}. ` : '', 'Somente o presbítero e quem escreveu podem vê-la.'),
    h('div', { class: 'ata-colunas' }, form, h('div', { class: 'ata-lado' }, anexos.secao, presbitero)));
  void anexos.listar().catch((erro) => avisar(mensagem(erro), true));
}

/** Apagar: primeiro os arquivos no Storage, depois a ata (o banco apaga as linhas dos anexos). */
function apagar(ctx: Contexto, ata: Ata) {
  return acao('Apagar ata', async () => {
    const sb = supabase();
    // Confere de novo: aprovada em outra tela não pode perder nada.
    const atual = dados(await sb.from('atas').select('aprovada').eq('id', ata.id)) as { aprovada: boolean }[];
    if (atual[0]?.aprovada !== false) throw new ErroAmigavel('Esta ata já foi aprovada ou apagada. Atualize a página.');
    await esvaziarPasta(ata.id, `${ata.congregacao_id}/${ata.id}`);
    alterou(await sb.from('atas').delete().eq('id', ata.id).select('id'));
    await ir(ctx, '', 'Ata apagada.');
  }, { classe: 'mini perigo', confirmar: `Apagar para sempre a ata "${ata.titulo}" e todos os arquivos dela? Não é possível desfazer.` });
}

function leitura(ctx: Contexto, ata: Ata, nomeCong: Map<string, string>, nomePessoa: Map<string, string>) {
  const anexos = secaoAnexos(ata.id, `${ata.congregacao_id}/${ata.id}`, false);
  const autor = ata.registrada_por && nomePessoa.get(ata.registrada_por);
  const quem = ata.aprovada_por && nomePessoa.get(ata.aprovada_por);
  const folha = h('article', { class: 'cartao folha' },
    h('p', { class: 'olho' }, ata.tipo),
    h('h2', {}, ata.titulo),
    h('dl', { class: 'ficha' },
      [['Data', porExtenso(ata.data_reuniao)], ['Congregação', nomeCong.get(ata.congregacao_id)], ['Local', ata.local], ['Escrita por', autor]]
        .filter(([, v]) => v).map(([r, v]) => h('div', {}, h('dt', {}, r), h('dd', {}, v)))),
    ata.participantes && h('h3', {}, 'Participantes'),
    ata.participantes && h('p', { class: 'corrido' }, ata.participantes),
    h('h3', {}, 'Texto da ata'),
    h('p', { class: ata.texto ? 'corrido' : 'suave' }, ata.texto ?? 'O texto não foi digitado. Veja os arquivos enviados.'));

  ctx.alvo.replaceChildren(voltar(ctx),
    h('div', { class: 'selada' },
      h('p', {}, situacao(ata), ' ',
        `${ata.aprovada_em ? `Em ${porExtenso(ata.aprovada_em)}` : ''}${quem ? ` por ${quem}` : ''}. Está guardada e não pode ser alterada.`),
      ctx.acesso.e_presbitero && acao('Reabrir ata', async () => {
        alterou(await supabase().from('atas').update({ aprovada: false }).eq('id', ata.id).select('id'));
        await ir(ctx, ata.id, 'Ata reaberta. Ela voltou a ser um rascunho.');
      }, { confirmar: `Reabrir "${ata.titulo}"? Ela voltará a ser um rascunho e poderá ser alterada.` })),
    h('div', { class: 'ata-colunas' }, folha, h('div', { class: 'ata-lado' }, anexos.secao)));
  void anexos.listar().catch((erro) => avisar(mensagem(erro), true));
}
