import type { Desenhar } from '../iniciar';
import { supabase } from '../supabase';
import { alterou, dados } from '../erros';
import { campo, h, marcacao, opcoes, selo, vazio } from '../dom';
import { abrirJanela, acao, texto } from '../ui';

interface Regiao { id: string; nome: string; ativa: boolean }

export const regioes: Desenhar = async ({ alvo, topo, recarregar }) => {
  const sb = supabase();
  const [lista, responsaveis, pessoas, congs] = await Promise.all([
    sb.from('regioes').select('id, nome, ativa').order('nome').then((r) => dados(r) as Regiao[]),
    sb.from('vinculos_regiao').select('perfil_id, regiao_id').then((r) => dados(r) as { perfil_id: string; regiao_id: string }[]),
    sb.from('perfis').select('id, nome, ativo').order('nome').then((r) => dados(r) as { id: string; nome: string; ativo: boolean }[]),
    sb.from('congregacoes').select('nome, regiao_id').order('nome').then((r) => dados(r) as { nome: string; regiao_id: string | null }[]),
  ]);
  const pastores = new Set(dados(await sb.from('vinculos').select('perfil_id').eq('papel', 'pastor')).map((v) => v.perfil_id as string));
  const nome = new Map(pessoas.map((p) => [p.id, p.nome]));

  const editar = (r?: Regiao) => abrirJanela({
    titulo: r ? 'Editar região' : 'Nova região',
    botao: 'Salvar',
    campos: [
      campo('Nome da região', h('input', { name: 'nome', required: true, value: r?.nome ?? '' })),
      marcacao('ativa', 's', 'Região ativa', r?.ativa ?? true),
    ],
    async enviar(f) {
      const registro = { nome: texto(f, 'nome'), ativa: f.has('ativa') };
      if (r) alterou(await sb.from('regioes').update(registro).eq('id', r.id).select('id'));
      else dados(await sb.from('regioes').insert(registro));
      await recarregar('Região salva.');
    },
  });

  const definirPastor = (r: Regiao) => {
    const atuais = new Set(responsaveis.filter((v) => v.regiao_id === r.id).map((v) => v.perfil_id));
    const candidatos = pessoas.filter((p) => p.ativo && pastores.has(p.id) && !atuais.has(p.id));
    abrirJanela({
      titulo: `Pastor da região ${r.nome}`,
      botao: 'Definir',
      campos: [
        campo('Pastor', h('select', { name: 'perfil_id', required: true },
          opcoes([{ valor: '', rotulo: candidatos.length ? 'Escolha…' : 'Nenhum pastor disponível' }, ...candidatos.map((p) => ({ valor: p.id, rotulo: p.nome }))])),
          'Aparecem as pessoas que já têm a função de pastor em alguma congregação.'),
      ],
      async enviar(f) {
        dados(await sb.from('vinculos_regiao').insert({ regiao_id: r.id, perfil_id: texto(f, 'perfil_id') }));
        await recarregar('Pastor de região definido.');
      },
    });
  };

  topo.replaceChildren(h('button', { type: 'button', class: 'botao', onclick: () => editar() }, 'Nova região'));
  if (!lista.length) return alvo.replaceChildren(vazio('Nenhuma região', 'Crie uma região para agrupar congregações sob um pastor responsável.'));

  alvo.replaceChildren(h('ul', { class: 'grade' }, lista.map((r) => {
    const daRegiao = congs.filter((c) => c.regiao_id === r.id);
    const donos = responsaveis.filter((v) => v.regiao_id === r.id);
    return h('li', { class: 'cartao' },
      h('h2', {}, r.nome),
      h('p', { class: 'etiquetas' }, selo(r.ativa ? 'Ativa' : 'Inativa', r.ativa ? 'ok' : 'erro')),
      h('h3', {}, 'Pastor responsável'),
      donos.length
        ? h('ul', { class: 'linhas' }, donos.map((v) => {
            const quem = nome.get(v.perfil_id) ?? 'Pessoa sem nome';
            return h('li', {}, h('span', {}, quem),
              acao('Remover', async () => {
                alterou(await sb.from('vinculos_regiao').delete().eq('regiao_id', r.id).eq('perfil_id', v.perfil_id).select('perfil_id'));
                await recarregar('Responsável removido.');
              }, { confirmar: `Remover ${quem} da região ${r.nome}?`, descricao: `Remover ${quem}` }));
          }))
        : h('p', { class: 'suave' }, 'Ainda não definido.'),
      h('h3', {}, 'Congregações'),
      h('p', { class: 'suave' }, daRegiao.length ? daRegiao.map((c) => c.nome).join(', ') : 'Nenhuma. A região é escolhida no cadastro da congregação.'),
      h('div', { class: 'acoes' },
        h('button', { type: 'button', class: 'mini', onclick: () => definirPastor(r) }, 'Definir pastor'),
        h('button', { type: 'button', class: 'mini', 'aria-label': `Editar ${r.nome}`, onclick: () => editar(r) }, 'Editar')));
  })));
};
