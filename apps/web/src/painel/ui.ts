/** Peças compartilhadas: janela de formulário, avisos de retorno e botões de ação. */
import { h } from './dom';
import { mensagem } from './erros';

/** Mostra o retorno numa área anunciada por leitores de tela. */
export function avisar(texto: string, erro = false) {
  const area = document.querySelector<HTMLElement>('#recado');
  if (!area) return;
  area.textContent = texto;
  area.classList.toggle('recado-erro', erro);
  if (texto) area.scrollIntoView({ block: 'nearest' });
}

interface Janela { titulo: string; campos: Node[]; botao: string; enviar: (dados: FormData) => Promise<void> }

/** Janela com formulário. Erros aparecem dentro dela, sem perder o que foi digitado. */
export function abrirJanela({ titulo, campos, botao, enviar }: Janela) {
  const retorno = h('p', { class: 'retorno', role: 'alert' });
  const grupo = h('fieldset', {}, ...campos);
  const salvar = h('button', { class: 'botao', type: 'submit' }, botao);
  const janela = h('dialog', { class: 'janela', 'aria-labelledby': 'titulo-janela' });
  const form = h('form', {},
    h('h2', { id: 'titulo-janela' }, titulo),
    grupo,
    retorno,
    h('div', { class: 'janela-acoes' },
      h('button', { class: 'botao botao-contorno', type: 'button', onclick: () => janela.close() }, 'Cancelar'),
      salvar));
  form.addEventListener('submit', async (evento) => {
    evento.preventDefault();
    const preenchido = new FormData(form);
    grupo.disabled = salvar.disabled = true;
    salvar.setAttribute('aria-busy', 'true');
    retorno.textContent = '';
    try {
      await enviar(preenchido);
      janela.close();
    } catch (erro) {
      retorno.textContent = mensagem(erro);
      grupo.disabled = salvar.disabled = false;
      salvar.removeAttribute('aria-busy');
    }
  });
  janela.append(form);
  janela.addEventListener('close', () => janela.remove());
  document.body.append(janela);
  janela.showModal();
}

/** Botão que executa uma ação no banco (com confirmação opcional). */
export function acao(rotulo: string, fazer: () => Promise<void>, opcoes: { classe?: string; confirmar?: string; descricao?: string; pressionado?: boolean } = {}) {
  const botao = h('button', {
    type: 'button',
    class: opcoes.classe ?? 'mini',
    'aria-label': opcoes.descricao,
    'aria-pressed': opcoes.pressionado === undefined ? undefined : String(opcoes.pressionado),
  }, rotulo);
  botao.addEventListener('click', async () => {
    if (opcoes.confirmar && !window.confirm(opcoes.confirmar)) return;
    botao.disabled = true;
    botao.setAttribute('aria-busy', 'true');
    avisar('');
    try {
      await fazer();
    } catch (erro) {
      avisar(mensagem(erro), true);
      botao.disabled = false;
    } finally {
      botao.removeAttribute('aria-busy');
    }
  });
  return botao;
}

export const texto = (f: FormData, nome: string) => String(f.get(nome) ?? '').trim();
export const opcional = (f: FormData, nome: string) => texto(f, nome) || null;

const DIA = new Intl.DateTimeFormat('pt-BR', { weekday: 'short', day: '2-digit', month: 'short', timeZone: 'UTC' });
export const DIAS = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];
/** "2026-12-31" -> "qui., 31 de dez." sem mudar de dia por causa do fuso. */
export const data = (iso: string) => DIA.format(new Date(`${iso}T12:00:00Z`));
export const hora = (h: string | null) => (h ? h.slice(0, 5).replace(':', 'h') : '');
export const hojeIso = () => {
  const d = new Date();
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
};
