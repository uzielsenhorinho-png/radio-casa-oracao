/** Proteção e montagem comum das páginas do painel. */
import { caminho } from '../lib/caminho';
import { supabase, configurado } from './supabase';
import { carregarAcesso, type Acesso } from './acesso';
import { PESSOAL, TELAS, icone, type Tela } from './menu';
import { mensagem, sessaoVencida } from './erros';
import { h, vazio } from './dom';
import { avisar } from './ui';

export interface Contexto {
  acesso: Acesso;
  alvo: HTMLElement;
  /** Botão principal ao lado do título da página. */
  topo: HTMLElement;
  recarregar: (recado?: string) => Promise<void>;
}
export type Desenhar = (ctx: Contexto) => Promise<void>;

const paraEntrar = (motivo?: string) => location.replace(`${caminho('/painel/entrar/')}${motivo ? `?motivo=${motivo}` : ''}`);

export async function iniciar(id: string, desenhar: Desenhar) {
  const alvo = document.querySelector<HTMLElement>('#tela');
  const topo = document.querySelector<HTMLElement>('#tela-acoes');
  if (!alvo || !topo || !configurado) return;
  const sb = supabase();
  try {
    const { data: s, error } = await sb.auth.getSession();
    if (error || !s.session) return paraEntrar(error ? 'expirada' : undefined);

    const nivel = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
    if (nivel.error) throw nivel.error;

    const acesso = await carregarAcesso(s.session.user.id);
    if (acesso.precisa_2_etapas && nivel.data.currentLevel !== 'aal2') return paraEntrar();

    let saindo = false;
    sb.auth.onAuthStateChange((evento) => {
      if (evento === 'SIGNED_OUT' && !saindo) paraEntrar('expirada');
    });
    document.querySelectorAll('[data-sair]').forEach((b) =>
      b.addEventListener('click', async () => {
        saindo = true;
        await sb.auth.signOut({ scope: 'local' });
        paraEntrar('saiu');
      }));

    montarMenu(acesso, id);

    const tela = TELAS.find((t) => t.id === id);
    if (!tela?.ve(acesso)) {
      alvo.replaceChildren(vazio('Esta área não está no seu acesso', 'Se você precisar dela, converse com o presbítero.'));
      return;
    }

    const contexto: Contexto = {
      acesso,
      alvo,
      topo,
      async recarregar(recado) {
        try {
          topo.replaceChildren();
          await desenhar(contexto);
          if (recado) avisar(recado);
        } catch (erro) {
          if (sessaoVencida(erro)) {
            await sb.auth.signOut({ scope: 'local' });
            return paraEntrar('expirada');
          }
          falhou(alvo, erro);
        }
      },
    };
    await contexto.recarregar();
  } catch (erro) {
    falhou(alvo, erro);
  } finally {
    alvo.removeAttribute('aria-busy');
  }
}

function falhou(alvo: HTMLElement, erro: unknown) {
  alvo.replaceChildren(h('div', { class: 'vazio', role: 'alert' },
    h('h2', {}, 'Não conseguimos abrir esta página'),
    h('p', {}, mensagem(erro)),
    h('button', { type: 'button', class: 'botao', onclick: () => location.reload() }, 'Tentar de novo')));
}

function montarMenu(acesso: Acesso, atual: string) {
  const item = (t: Tela) =>
    h('li', {}, h('a', { href: t.href, 'aria-current': t.id === atual ? 'page' : undefined }, icone(t.icone), h('span', {}, t.nome)));
  const vistas = TELAS.filter((t) => t.ve(acesso));
  const igreja = vistas.filter((t) => !PESSOAL.includes(t.id));
  document.querySelector('#menu-lista')?.replaceChildren(
    ...vistas.filter((t) => PESSOAL.includes(t.id)).map(item),
    ...(igreja.length
      ? [h('li', {}, h('p', { class: 'menu-grupo', id: 'menu-igreja' }, 'Organizar a igreja'), h('ul', { 'aria-labelledby': 'menu-igreja' }, igreja.map(item)))]
      : []));
  const quem = document.querySelector('#quem');
  if (quem) quem.textContent = acesso.nome;
}
