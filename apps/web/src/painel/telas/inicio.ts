import type { Desenhar } from '../iniciar';
import { caminho } from '../../lib/caminho';
import { descreverAcesso } from '../acesso';
import { TELAS, icone } from '../menu';
import { h, vazio } from '../dom';
import { supabase } from '../supabase';
import { data, hora, hojeIso } from '../ui';

interface Minha { confirmacao: string; escalas: { titulo: string; data: string; hora: string | null; local: string | null } | null }

export const inicio: Desenhar = async ({ acesso, alvo }) => {
  const saudacao = document.querySelector('#saudacao');
  const agora = new Date().getHours();
  const periodo = agora < 12 ? 'Bom dia' : agora < 18 ? 'Boa tarde' : 'Boa noite';
  if (saudacao) saudacao.textContent = `${periodo}${acesso.nome ? `, ${acesso.nome.split(' ')[0]}` : ''}`;
  const funcoes = descreverAcesso(acesso);
  document.querySelector('#funcoes')?.replaceChildren(...funcoes.map((f) => h('li', {}, f)));

  if (!funcoes.length) {
    alvo.replaceChildren(vazio('Cadastro sem função', 'Sua conta ainda não está ligada a uma congregação. Fale com o presbítero.'));
    return;
  }

  // Próximas escalas da própria pessoa. Se falhar, o início continua funcionando.
  const { data: linhas } = await supabase()
    .from('escala_participantes')
    .select('confirmacao, escalas(titulo, data, hora, local)')
    .eq('perfil_id', acesso.id);
  const proximas = ((linhas ?? []) as unknown as Minha[])
    .filter((l) => l.escalas && l.escalas.data >= hojeIso())
    .sort((a, b) => a.escalas!.data.localeCompare(b.escalas!.data));
  const proxima = proximas[0];
  const pendentes = proximas.filter((l) => l.confirmacao === 'pendente').length;

  alvo.replaceChildren(
    proxima
      ? h('a', { class: 'proxima', href: caminho('/painel/minhas-escalas/') },
          h('span', { class: 'proxima-olho' }, 'Sua próxima escala'),
          h('strong', {}, proxima.escalas!.titulo),
          h('span', {}, [data(proxima.escalas!.data), hora(proxima.escalas!.hora), proxima.escalas!.local].filter(Boolean).join(' · ')),
          pendentes > 0 && h('span', { class: 'proxima-pendente' }, pendentes === 1 ? '1 escala esperando sua resposta' : `${pendentes} escalas esperando sua resposta`))
      : '',
    h('h2', { class: 'subtitulo' }, 'Atalhos'),
    h('ul', { class: 'atalhos' }, TELAS.filter((t) => t.id !== 'inicio' && t.ve(acesso)).map((t) =>
      h('li', {}, h('a', { href: t.href },
        h('span', { class: 'atalho-arco' }, icone(t.icone)),
        h('strong', {}, t.nome),
        h('span', { class: 'atalho-resumo' }, t.resumo))))));
};
