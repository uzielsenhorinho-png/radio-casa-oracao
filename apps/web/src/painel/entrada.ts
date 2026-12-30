/** Tela de entrada: login, esqueci a senha, criar senha (convite/recuperação) e 2 etapas. */
import { caminho } from '../lib/caminho';
import { configurado, supabase } from './supabase';
import { carregarAcesso } from './acesso';
import { mensagem } from './erros';

const PENDENTE = 'criar-senha';

export function iniciarEntrada() {
  // Sem as variáveis de ambiente, nada é conectado.
  if (!configurado) return;

  // Ler o endereço antes de criar o cliente, que consome o que vem depois do "#".
  const doLink = new URLSearchParams(location.hash.slice(1));
  const motivo = new URLSearchParams(location.search).get('motivo');
  const tipo = doLink.get('type');
  if (tipo === 'invite' || tipo === 'recovery') sessionStorage.setItem(PENDENTE, tipo);

  const sb = supabase();
  const el = <T extends HTMLElement>(id: string) => document.getElementById(id) as T;
  const formularios = ['entrar', 'esqueci', 'nova-senha', 'codigo'].map((id) => el<HTMLFormElement>(id));
  const retorno = el('retorno');
  const aviso = el('aviso');
  let fator = '';

  const TITULOS: Record<string, [string, string]> = {
    entrar: ['Que bom ter você aqui', 'Área restrita para a liderança e os obreiros.'],
    esqueci: ['Esqueci minha senha', 'Vamos enviar um link para o seu e-mail para você criar outra.'],
    'nova-senha': ['Crie sua senha', 'É a senha que você vai usar para entrar.'],
    codigo: ['Só mais um passo', 'Digite o código que aparece no aplicativo do seu celular.'],
  };

  function mostrar(id: string, titulo = TITULOS[id]![0], apoio = TITULOS[id]![1]) {
    for (const f of formularios) f.hidden = f.id !== id;
    el('titulo').textContent = titulo;
    el('apoio').textContent = apoio;
    retorno.textContent = '';
    retorno.classList.remove('erro');
    const form = el<HTMLFormElement>(id);
    const campos = form.querySelector('fieldset')!;
    campos.disabled = false;
    form.querySelector<HTMLInputElement>('input')?.focus();
  }

  /** Com sessão aberta, decide o próximo passo. */
  async function seguir() {
    const { data: s } = await sb.auth.getSession();
    if (!s.session) return mostrar('entrar');

    const nivel = await sb.auth.mfa.getAuthenticatorAssuranceLevel();
    if (nivel.error) throw nivel.error;
    const aal2 = nivel.data.currentLevel === 'aal2';
    const temFator = nivel.data.nextLevel === 'aal2';

    if (sessionStorage.getItem(PENDENTE)) {
      // O Supabase só troca a senha de quem tem fator depois do código, mesmo com a exigência desligada.
      return !aal2 && temFator ? pedirCodigo() : mostrar('nova-senha');
    }

    const acesso = await carregarAcesso(s.session.user.id);
    if (!aal2 && acesso.precisa_2_etapas) return temFator ? pedirCodigo() : cadastrarFator();
    location.replace(caminho('/painel/'));
  }

  async function pedirCodigo() {
    const lista = await sb.auth.mfa.listFactors();
    if (lista.error) throw lista.error;
    const totp = lista.data.totp[0];
    if (!totp) return cadastrarFator();
    fator = totp.id;
    el('cadastro').hidden = true;
    mostrar('codigo');
  }

  async function cadastrarFator() {
    // Cadastros abandonados no meio impedem um novo.
    const lista = await sb.auth.mfa.listFactors();
    if (lista.error) throw lista.error;
    for (const f of lista.data.all.filter((x) => x.factor_type === 'totp' && x.status === 'unverified')) {
      await sb.auth.mfa.unenroll({ factorId: f.id });
    }
    const novo = await sb.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'Autenticador' });
    if (novo.error) throw novo.error;
    fator = novo.data.id;
    const qr = Object.assign(new Image(200, 200), { id: 'qr', alt: 'Código QR para o aplicativo de códigos', src: novo.data.totp.qr_code });
    el('qr-caixa').replaceChildren(qr);
    el('chave-manual').textContent = novo.data.totp.secret;
    el('cadastro').hidden = false;
    mostrar('codigo', 'Proteja sua conta', 'Sua função pede uma segunda confirmação pelo celular. Você configura uma vez só.');
  }

  function aoEnviar(id: string, fazer: (dados: FormData) => Promise<void>) {
    const form = el<HTMLFormElement>(id);
    form.addEventListener('submit', async (evento) => {
      evento.preventDefault();
      const preenchido = new FormData(form);
      const campos = form.querySelector('fieldset')!;
      campos.disabled = true;
      const botao = form.querySelector<HTMLButtonElement>('[type=submit]')!;
      botao.setAttribute('aria-busy', 'true');
      retorno.textContent = 'Um momento…';
      retorno.classList.remove('erro');
      try {
        await fazer(preenchido);
      } catch (erro) {
        retorno.textContent = mensagem(erro);
        retorno.classList.add('erro');
        retorno.scrollIntoView({ block: 'nearest' });
        campos.disabled = false;
      } finally {
        botao.removeAttribute('aria-busy');
      }
    });
  }

  aoEnviar('entrar', async (f) => {
    const { error } = await sb.auth.signInWithPassword({ email: String(f.get('email')), password: String(f.get('senha')) });
    if (error) throw error;
    el<HTMLFormElement>('entrar').reset();
    aviso.hidden = true;
    await seguir();
  });

  aoEnviar('esqueci', async (f) => {
    const { error } = await sb.auth.resetPasswordForEmail(String(f.get('email')), { redirectTo: new URL(caminho('/painel/entrar/'), location.origin).href });
    if (error) throw error;
    // Mesma resposta exista ou não a conta, para não revelar quem tem cadastro.
    retorno.textContent = 'Se este e-mail tiver cadastro, o link chega em alguns minutos. Olhe também a caixa de spam (lixo eletrônico).';
    el<HTMLFormElement>('esqueci').querySelector('fieldset')!.disabled = false;
  });

  aoEnviar('nova-senha', async (f) => {
    const nova = String(f.get('nova'));
    if (nova !== String(f.get('repetida'))) {
      retorno.textContent = 'As duas senhas não são iguais. Digite de novo.';
      retorno.classList.add('erro');
      el<HTMLFormElement>('nova-senha').querySelector('fieldset')!.disabled = false;
      return;
    }
    const { error } = await sb.auth.updateUser({ password: nova });
    if (error) throw error;
    sessionStorage.removeItem(PENDENTE);
    el<HTMLFormElement>('nova-senha').reset();
    await seguir();
  });

  aoEnviar('codigo', async (f) => {
    const { error } = await sb.auth.mfa.challengeAndVerify({ factorId: fator, code: String(f.get('digitos')).trim() });
    el<HTMLFormElement>('codigo').reset();
    if (error) throw error;
    await seguir();
  });

  document.querySelectorAll<HTMLInputElement>('[data-mostrar-senha]').forEach((caixa) => {
    const form = caixa.form!;
    const senhas = [...form.querySelectorAll<HTMLInputElement>('input[type=password]')];
    const aplicar = (ver: boolean) => senhas.forEach((c) => (c.type = ver ? 'text' : 'password'));
    caixa.addEventListener('change', () => aplicar(caixa.checked));
    form.addEventListener('reset', () => aplicar(false));
  });

  document.querySelectorAll<HTMLButtonElement>('[data-ir]').forEach((b) => b.addEventListener('click', () => mostrar(b.dataset.ir!)));
  document.querySelector('[data-cancelar]')?.addEventListener('click', async () => {
    sessionStorage.removeItem(PENDENTE);
    await sb.auth.signOut({ scope: 'local' });
    mostrar('entrar');
  });

  const recado = doLink.get('error_description')
    ? 'Este link não vale mais. Toque em “Esqueci minha senha” para receber outro.'
    : motivo === 'expirada' ? 'Por segurança, seu acesso terminou. Entre de novo.'
    : motivo === 'saiu' ? 'Você saiu com segurança. Até logo!' : '';
  if (recado) {
    aviso.textContent = recado;
    aviso.hidden = false;
  }

  el<HTMLFormElement>('entrar').querySelector('fieldset')!.disabled = false;
  seguir().catch((erro) => {
    mostrar('entrar');
    retorno.textContent = mensagem(erro);
    retorno.classList.add('erro');
    retorno.scrollIntoView({ block: 'nearest' });
  });
}
