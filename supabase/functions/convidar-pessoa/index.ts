// Convida uma pessoa por e-mail e já cria perfil, vínculo e cargos.
// Só o presbítero pode chamar. A chave service_role vem do ambiente da função.
import { createClient } from "npm:@supabase/supabase-js@2.121.0";

const ORIGENS = ["https://casadojesuscristo.com.br", "https://uzielsenhorinho-png.github.io", "http://localhost:4321"];
// "presbitero" fica de fora de propósito: não se cria presbítero por aqui.
const PAPEIS = ["pastor", "secretario", "tesoureiro", "lider", "midia", "obreiro", "membro"];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

interface Convite {
  email: string;
  nome: string;
  congregacao_id: string;
  papel: string;
  cargo_ids: string[];
}

function lerConvite(corpo: unknown): Convite | null {
  if (typeof corpo !== "object" || corpo === null) return null;
  const { email, nome, congregacao_id, papel, cargo_ids = [] } = corpo as Record<string, unknown>;
  if (typeof email !== "string" || email.length > 254 || !EMAIL.test(email.trim())) return null;
  if (typeof nome !== "string" || nome.trim().length === 0 || nome.length > 120) return null;
  if (typeof congregacao_id !== "string" || !UUID.test(congregacao_id)) return null;
  if (typeof papel !== "string" || !PAPEIS.includes(papel)) return null;
  if (!Array.isArray(cargo_ids) || cargo_ids.length > 20) return null;
  if (!cargo_ids.every((id) => typeof id === "string" && UUID.test(id))) return null;
  return {
    email: email.trim().toLowerCase(),
    nome: nome.trim(),
    congregacao_id,
    papel,
    cargo_ids: [...new Set((cargo_ids as string[]).map((id) => id.toLowerCase()))],
  };
}

Deno.serve(async (req) => {
  const origem = req.headers.get("Origin");
  const cabecalhos: Record<string, string> = { "Content-Type": "application/json", "Vary": "Origin" };
  if (origem && ORIGENS.includes(origem)) {
    cabecalhos["Access-Control-Allow-Origin"] = origem;
    cabecalhos["Access-Control-Allow-Methods"] = "POST, OPTIONS";
    cabecalhos["Access-Control-Allow-Headers"] = "authorization, apikey, content-type, x-client-info";
  }
  const responder = (status: number, corpo: unknown) =>
    new Response(JSON.stringify(corpo), { status, headers: cabecalhos });

  if (origem && !ORIGENS.includes(origem)) return responder(403, { erro: "Origem não permitida." });
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cabecalhos });
  if (req.method !== "POST") return responder(405, { erro: "Método não permitido." });

  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const autorizacao = req.headers.get("Authorization") ?? "";
    const token = autorizacao.replace(/^Bearer\s+/i, "");
    if (!token) return responder(401, { erro: "Faça login." });

    // Cliente com o JWT de quem chamou: vale o que o banco permite a essa pessoa.
    const chamador = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: autorizacao } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: sessao, error: erroSessao } = await chamador.auth.getUser(token);
    if (erroSessao || !sessao.user) return responder(401, { erro: "Faça login." });

    const { data: acesso, error: erroAcesso } = await chamador.rpc("meu_acesso");
    if (erroAcesso) throw erroAcesso;
    if (acesso?.ativo !== true || acesso?.e_presbitero !== true) {
      return responder(403, { erro: "Sem permissão." });
    }

    // Com a exigência das 2 etapas ligada (meu_acesso), a sessão tem de ser aal2.
    // O token já foi validado acima por getUser; aqui só lemos o nível dele.
    let nivel = "";
    try {
      const carga = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
      nivel = JSON.parse(atob(carga.padEnd(Math.ceil(carga.length / 4) * 4, "="))).aal ?? "";
    } catch { /* token malformado: nível fica vazio */ }
    if (acesso.precisa_2_etapas === true && nivel !== "aal2") {
      return responder(403, { erro: "Confirme o código de verificação em 2 etapas para convidar." });
    }

    const convite = lerConvite(await req.json().catch(() => null));
    if (!convite) return responder(400, { erro: "Dados inválidos." });

    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // Confere tudo antes de enviar o e-mail.
    const congregacao = await admin.from("congregacoes").select("id")
      .eq("id", convite.congregacao_id).eq("ativa", true).maybeSingle();
    if (congregacao.error) throw congregacao.error;
    if (!congregacao.data) return responder(400, { erro: "Dados inválidos." });
    if (convite.cargo_ids.length > 0) {
      const cargos = await admin.from("cargos").select("id").in("id", convite.cargo_ids)
        .eq("congregacao_id", convite.congregacao_id).eq("ativo", true);
      if (cargos.error) throw cargos.error;
      if (cargos.data.length !== convite.cargo_ids.length) return responder(400, { erro: "Dados inválidos." });
    }

    const enviado = await admin.auth.admin.inviteUserByEmail(convite.email);
    if (enviado.error) {
      if (enviado.error.code === "email_exists") {
        return responder(409, { erro: "Não foi possível convidar: este e-mail já tem cadastro." });
      }
      throw enviado.error;
    }
    const id = enviado.data.user.id;

    const perfil = await admin.from("perfis").insert({ id, nome: convite.nome });
    if (perfil.error) {
      if (perfil.error.code === "23505") {
        return responder(409, { erro: "Não foi possível convidar: este e-mail já tem cadastro." });
      }
      throw perfil.error;
    }

    try {
      const vinculo = await admin.from("vinculos")
        .insert({ perfil_id: id, congregacao_id: convite.congregacao_id, papel: convite.papel });
      if (vinculo.error) throw vinculo.error;
      if (convite.cargo_ids.length > 0) {
        const atribuidos = await admin.from("pessoa_cargos").insert(
          convite.cargo_ids.map((cargo_id) => ({
            perfil_id: id,
            congregacao_id: convite.congregacao_id,
            cargo_id,
          })),
        );
        if (atribuidos.error) throw atribuidos.error;
      }
    } catch (erro) {
      // Desfaz só o que esta chamada criou (vínculo e cargos saem em cascata).
      // A conta de login fica sem poder algum e um novo convite completa o cadastro.
      const desfeito = await admin.from("perfis").delete().eq("id", id);
      if (desfeito.error) console.error("convidar-pessoa: perfil incompleto", id, desfeito.error.code);
      throw erro;
    }

    console.log("convidar-pessoa: convite", { por: sessao.user.id, convidado: id });
    return responder(201, { id });
  } catch (erro) {
    console.error("convidar-pessoa:", (erro as { code?: string }).code ?? (erro as Error).name);
    return responder(500, { erro: "Não foi possível concluir o convite." });
  }
});
