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
  if (sessaoVencida(e)) return 'Sua sessão venceu. Entre novamente.';
  if (/failed to fetch|networkerror|load failed|failed to send a request/i.test(texto)) return 'Sem conexão com o sistema. Confira a internet e tente de novo.';
  if (e.status === 429 || /rate limit|too many/i.test(texto)) return 'Muitas tentativas. Espere alguns minutos e tente de novo.';
  switch (e.code) {
    case '42501': return 'Você não tem permissão para fazer isso.';
    case '23505': return 'Esse registro já existe.';
    case '23503': return 'Esse item está ligado a outros registros (ou um deles não existe mais).';
    case '23502':
    case '23514':
    case '22P02': return 'Algum campo está vazio ou preenchido de forma inválida.';
    case '42P01':
    case '42703':
    case 'PGRST202':
    case 'PGRST204':
    case 'PGRST205': return 'O banco de dados ainda não está atualizado. Avise o responsável pelo sistema.';
    case 'weak_password': return 'Senha fraca. Use uma senha mais longa, misturando letras e números.';
    case 'same_password': return 'A nova senha precisa ser diferente da anterior.';
    case 'invalid_credentials': return 'Não foi possível entrar. Confira o e-mail e a senha.';
    case 'mfa_verification_failed':
    case 'mfa_challenge_expired': return 'Código incorreto ou vencido. Digite o código atual do aplicativo.';
    default: return 'Algo não deu certo. Tente novamente.';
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
