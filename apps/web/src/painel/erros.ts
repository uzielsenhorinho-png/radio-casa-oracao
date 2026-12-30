/** Traduz erros do banco, do login e da rede para uma linguagem simples. */
interface ErroQualquer { code?: string; message?: string; status?: number; name?: string }

export class ErroAmigavel extends Error {}

export const semPermissao = () => new ErroAmigavel('Você não tem permissão para fazer isso.');

export function sessaoVencida(erro: unknown): boolean {
  const e = erro as ErroQualquer;
  return e?.code === 'PGRST301' || e?.code === 'PGRST303' || /jwt expired/i.test(e?.message ?? '');
}

export function mensagem(erro: unknown): string {
  if (erro instanceof ErroAmigavel) return erro.message;
  const e = (erro ?? {}) as ErroQualquer;
  const texto = e.message ?? '';
  if (sessaoVencida(e)) return 'Por segurança, seu acesso terminou. Entre de novo.';
  if (/failed to fetch|networkerror|load failed|failed to send a request/i.test(texto)) return 'Sem conexão. Confira a internet e tente de novo.';
  if (e.status === 429 || /rate limit|too many/i.test(texto)) return 'Foram muitas tentativas. Espere alguns minutos e tente de novo.';
  switch (e.code) {
    case '42501': return 'Você não tem permissão para fazer isso.';
    case '23505': return 'Isso já está cadastrado.';
    case '23503': return 'Não foi possível: este item está ligado a outros cadastros, ou um deles já não existe.';
    case '23502':
    case '23514':
    case '22P02': return 'Confira o formulário: há um campo vazio ou preenchido errado.';
    case '42P01':
    case '42703':
    case 'PGRST202':
    case 'PGRST204':
    case 'PGRST205': return 'O sistema precisa de uma atualização. Avise quem cuida dele.';
    case 'weak_password': return 'Essa senha é fácil de adivinhar. Use uma maior, misturando letras e números.';
    case 'same_password': return 'Escolha uma senha diferente da anterior.';
    case 'invalid_credentials': return 'Não foi possível entrar. Confira o e-mail e a senha.';
    case 'mfa_verification_failed':
    case 'mfa_challenge_expired': return 'Código errado ou fora do prazo. Digite o que aparece agora no aplicativo.';
    default: return 'Algo não deu certo. Tente de novo em instantes.';
  }
}

/** Resposta do supabase-js -> dados, ou lança o erro. */
export function dados<T>(resposta: { data: T | null; error: unknown }): T {
  if (resposta.error) throw resposta.error;
  return resposta.data as T;
}

/** Para alterar/apagar: o RLS não dá erro, só não muda nada. */
export function alterou(resposta: { data: unknown[] | null; error: unknown }) {
  if (!dados(resposta).length) throw semPermissao();
}
