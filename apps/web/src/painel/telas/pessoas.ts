import type { Desenhar } from '../iniciar';
import { PAPEIS, type Papel } from '../acesso';
import { supabase } from '../supabase';
import { ErroAmigavel, alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { abrirJanela, avisar, texto } from '../ui';

interface Pessoa { id: string; nome: string; telefone: string | null; ativo: boolean }
interface Vinculo { perfil_id: string; congregacao_id: string; papel: Papel }
interface PessoaCargo { perfil_id: string; congregacao_id: string; cargo_id: string }
interface Cargo { id: string; congregacao_id: string; nome: string; ativo: boolean }

/** A função de convite devolve o motivo no corpo da resposta. */
async function motivoDoConvite(erro: unknown): Promise<unknown> {
  const resposta = (erro as { context?: unknown }).context;
  if (!(resposta instanceof Response)) return erro;
  const corpo = await resposta.clone().json().catch(() => null) as { erro?: string; error?: string } | null;
  const motivo = corpo?.erro ?? corpo?.error;
  if (typeof motivo === 'string' && motivo) return new ErroAmigavel(motivo);
  if (resposta.status === 403) return new ErroAmigavel('Você não tem permissão para convidar.');
  return new ErroAmigavel('Não foi possível enviar o convite. Confira os dados e tente de novo.');
}

export const pessoas: Desenhar = async ({ acesso, alvo, topo, recarregar }) => {
  const sb = supabase();
  const [gente, vinculos, atribuidos, cargos, congs] = await Promise.all([
    sb.from('perfis').select('id, nome, telefone, ativo').order('nome').then((r) => dados(r) as Pessoa[]),
    sb.from('vinculos').select('perfil_id, congregacao_id, papel').then((r) => dados(r) as Vinculo[]),
    sb.from('pessoa_cargos').select('perfil_id, congregacao_id, cargo_id').then((r) => dados(r) as PessoaCargo[]),
    sb.from('cargos').select('id, congregacao_id, nome, ativo').order('nome').then((r) => dados(r) as Cargo[]),
    sb.from('congregacoes').select('id, nome, ativa').order('nome').then((r) => dados(r) as { id: string; nome: string; ativa: boolean }[]),
  ]);
  const nomeCong = new Map(congs.map((c) => [c.id, c.nome]));
  const nomeCargo = new Map(cargos.map((c) => [c.id, c.nome]));
  // Cada congregação tem a sua própria lista.
  const cargosDe = (cong: string) => cargos.filter((c) => c.congregacao_id === cong);
  const escolhaCong = (ids: { id: string; nome: string }[]) =>
    opcoes(ids.map((c) => ({ valor: c.id, rotulo: c.nome })));

  const convidar = () => {
    const caixas = h('fieldset', { class: 'grupo', 'aria-live': 'polite' });
    const desenharCaixas = (cong: string) => {
      const ativos = cargosDe(cong).filter((c) => c.ativo);
      caixas.replaceChildren(
        h('legend', {}, 'Cargos (opcional)'),
        ...(ativos.length ? ativos.map((c) => marcacao('cargo', c.id, c.nome))
          : [h('p', { class: 'dica' }, cong ? 'Esta congregação ainda não tem cargos.' : 'Escolha a congregação para ver os cargos.')]));
    };
    const seletor = h('select', { name: 'congregacao_id', required: true, onchange: () => desenharCaixas(seletor.value) },
      opcoes([{ valor: '', rotulo: 'Escolha…' }]), escolhaCong(congs.filter((c) => c.ativa)));
    desenharCaixas('');
    abrirJanela({
      titulo: 'Convidar pessoa',
      botao: 'Enviar convite',
      campos: [
        campo('Nome completo', h('input', { name: 'nome', required: true, maxlength: 120, autocomplete: 'off' })),
        campo('E-mail', h('input', { name: 'email', type: 'email', required: true, autocomplete: 'off' }), 'A pessoa receberá um link para criar a própria senha.'),
        campo('Congregação', seletor),
        campo('Função', h('select', { name: 'papel', required: true, value: 'obreiro' },
          // Presbítero não se cria por convite (a função do banco recusa).
          opcoes((Object.keys(PAPEIS) as Papel[]).filter((p) => p !== 'presbitero').map((p) => ({ valor: p, rotulo: PAPEIS[p] }))))),
        caixas,
      ],
      async enviar(f) {
        const { error } = await sb.functions.invoke('convidar-pessoa', {
          body: {
            email: texto(f, 'email'), nome: texto(f, 'nome'), congregacao_id: texto(f, 'congregacao_id'),
            papel: texto(f, 'papel'), cargo_ids: f.getAll('cargo').map(String),
          },
        });
        if (error) throw await motivoDoConvite(error);
        await recarregar(`Convite enviado para ${texto(f, 'email')}.`);
      },
    });
  };

  const definirCargos = (p: Pessoa) => {
    const onde = congs.filter((c) => vinculos.some((v) => v.perfil_id === p.id && v.congregacao_id === c.id));
    if (!onde.length) return avisar(`${p.nome} ainda não faz parte de nenhuma congregação no sistema.`, true);
    const tem = (cong: string) => new Set(atribuidos.filter((a) => a.perfil_id === p.id && a.congregacao_id === cong).map((a) => a.cargo_id));
    const caixas = h('fieldset', { class: 'grupo' });
    const desenharCaixas = (cong: string) => caixas.replaceChildren(
      h('legend', {}, 'Cargos'),
      ...cargosDe(cong).filter((c) => c.ativo || tem(cong).has(c.id)).map((c) => marcacao('cargo', c.id, c.nome, tem(cong).has(c.id))));
    const seletor = h('select', { name: 'congregacao_id', onchange: () => desenharCaixas(seletor.value) }, escolhaCong(onde));
    desenharCaixas(onde[0]!.id);
    abrirJanela({
      titulo: `Cargos de ${p.nome}`,
      botao: 'Salvar',
      campos: [campo('Congregação', seletor), caixas],
      async enviar() {
        // O FormData ignora campos desativados durante o envio: lê direto da tela.
        const cong = seletor.value;
        const marcados = new Set([...caixas.querySelectorAll<HTMLInputElement>('input:checked')].map((i) => i.value));
        const antes = tem(cong);
        const novos = [...marcados].filter((id) => !antes.has(id));
        const fora = [...antes].filter((id) => !marcados.has(id));
        if (novos.length) dados(await sb.from('pessoa_cargos').insert(novos.map((cargo_id) => ({ perfil_id: p.id, congregacao_id: cong, cargo_id }))));
        if (fora.length) alterou(await sb.from('pessoa_cargos').delete().eq('perfil_id', p.id).eq('congregacao_id', cong).in('cargo_id', fora).select('cargo_id'));
        await recarregar('Cargos salvos.');
      },
    });
  };

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: convidar }, 'Convidar pessoa'));
  if (!gente.length) return alvo.replaceChildren(vazio('Ainda não há pessoas cadastradas', 'Toque em “Convidar pessoa” para chamar a primeira.'));

  const busca = h('input', { type: 'search', placeholder: 'Digite o nome da pessoa', enterkeyhint: 'search' });
  // Procurar "joao" também encontra "João".
  const simples = (t: string) => t.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replace(/\s+/g, ' ').trim();
  const nada = h('p', { class: 'suave', role: 'status' });
  const itens = gente.map((p) => {
    const dele = vinculos.filter((v) => v.perfil_id === p.id);
    const seus = [...new Set(atribuidos.filter((a) => a.perfil_id === p.id).map((a) => nomeCargo.get(a.cargo_id)).filter(Boolean))];
    return h('li', { class: 'pessoa', 'data-nome': simples(p.nome) },
      h('div', {},
        h('h2', { dir: 'auto' }, p.nome, p.id === acesso.id ? ' (você)' : ''),
        h('p', { class: 'suave' }, dele.length
          ? dele.map((v) => `${PAPEIS[v.papel] ?? v.papel} · ${nomeCong.get(v.congregacao_id) ?? 'congregação'}`).join('; ')
          : 'Sem congregação'),
        p.telefone && h('p', { class: 'suave' }, p.telefone),
        h('p', { class: 'etiquetas' }, !p.ativo && selo('Inativo', 'erro'), seus.map((n) => selo(n!)))),
      h('button', { type: 'button', class: 'mini', 'aria-label': `Cargos de ${p.nome}`, onclick: () => definirCargos(p) }, 'Cargos'));
  });
  busca.addEventListener('input', () => {
    const q = simples(busca.value);
    let visiveis = 0;
    for (const li of itens) {
      li.hidden = !li.dataset.nome!.includes(q);
      if (!li.hidden) visiveis++;
    }
    nada.textContent = visiveis ? '' : 'Nenhuma pessoa encontrada com esse nome.';
  });
  alvo.replaceChildren(h('div', { class: 'filtro' }, campo('Procurar pessoa', busca)), h('ul', { class: 'lista' }, itens), nada);
};
