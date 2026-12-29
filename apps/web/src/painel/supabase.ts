/** Cliente do Supabase no navegador. Só a URL e a chave pública (anon): o banco decide o acesso. */
import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const url = import.meta.env.PUBLIC_SUPABASE_URL;
const chave = import.meta.env.PUBLIC_SUPABASE_ANON_KEY;

let cliente: SupabaseClient | null = null;

/** Para o envio de arquivo com barra de progresso (o supabase-js não informa o andamento). */
export const projeto = { url, chave };

export function supabase(): SupabaseClient {
  if (!url || !chave) throw new Error('Sistema em preparação.');
  // sessionStorage: a sessão termina ao fechar a aba (aparelhos da igreja são compartilhados).
  cliente ??= createClient(url, chave, { auth: { storage: window.sessionStorage } });
  return cliente;
}

export const configurado = Boolean(url && chave);
