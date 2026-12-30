/** Digitalizações da ata: validar, enviar (com progresso), abrir por link temporário e remover. */
import { projeto, supabase } from './supabase';
import { ErroAmigavel, alterou, dados, mensagem, semPermissao } from './erros';
import { h, selo } from './dom';
import { acao, avisar } from './ui';

export interface Arquivo { id: string; ata_id: string; caminho_storage: string; nome_original: string; tipo_mime: string; tamanho_bytes: number; criado_em: string }

const BALDE = 'atas';
const LIMITE = 20 * 1024 * 1024;
const VALIDADE = 60; // segundos
const TIPOS: Record<string, string> = { pdf: 'application/pdf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp', heic: 'image/heic' };
const ACEITA = '.pdf,.jpg,.jpeg,.png,.webp,.heic,application/pdf,image/jpeg,image/png,image/webp,image/heic';

const balde = () => supabase().storage.from(BALDE);
const tamanho = (b: number) => b < 1024 * 1024 ? `${Math.max(1, Math.round(b / 1024))} KB` : `${(b / 1024 / 1024).toFixed(1).replace('.', ',')} MB`;

/** Confere tipo e tamanho antes de enviar. O banco confere de novo. */
function conferir(f: File) {
  const ext = f.name.split('.').pop()?.toLowerCase() ?? '';
  // Alguns aparelhos não informam o tipo (comum em HEIC): vale a extensão.
  const mime = Object.values(TIPOS).includes(f.type) ? f.type : TIPOS[ext];
  if (!mime) throw new ErroAmigavel(`"${f.name}" não pode ser enviado. Envie uma foto (JPG, PNG, HEIC ou WEBP) ou um PDF.`);
  if (f.size > LIMITE) throw new ErroAmigavel(`"${f.name}" tem ${tamanho(f.size)}. Cada arquivo pode ter até 20 MB.`);
  if (!f.size) throw new ErroAmigavel(`"${f.name}" está vazio.`);
  return { mime, ext: Object.keys(TIPOS).find((e) => TIPOS[e] === mime)! };
}

async function subir(caminho: string, arquivo: File, mime: string, andamento: (fracao: number) => void) {
  const { data } = await supabase().auth.getSession();
  if (!data.session) throw { code: 'PGRST301' };
  const token = data.session.access_token;
  await new Promise<void>((ok, falha) => {
    const x = new XMLHttpRequest();
    x.open('POST', `${projeto.url}/storage/v1/object/${BALDE}/${caminho}`);
    x.setRequestHeader('authorization', `Bearer ${token}`);
    x.setRequestHeader('apikey', projeto.chave!);
    x.setRequestHeader('content-type', mime);
    x.upload.onprogress = (e) => { if (e.lengthComputable) andamento(e.loaded / e.total); };
    x.onerror = () => falha(new ErroAmigavel('A internet caiu durante o envio. Confira a conexão e tente de novo.'));
    x.onload = () => {
      if (x.status < 300) return ok();
      // O Storage às vezes responde 400 e põe o código verdadeiro no corpo.
      if (/"(403|401)"|row-level security/i.test(x.responseText) || x.status === 403) return falha(semPermissao());
      if (x.status === 413 || /"413"|too large|exceeded/i.test(x.responseText)) return falha(new ErroAmigavel('O arquivo é grande demais. Cada um pode ter até 20 MB.'));
      falha(new ErroAmigavel('Não foi possível enviar o arquivo. Tente de novo.'));
    };
    x.send(arquivo);
  });
}

/** Nome dos arquivos que ainda existem na pasta da ata. */
async function naPasta(pasta: string) {
  return dados(await balde().list(pasta, { limit: 1000 })).map((o) => `${pasta}/${o.name}`);
}

/** Apaga do Storage e confirma: sem permissão, a API responde sem erro e não apaga nada. */
async function apagarDoStorage(pasta: string, caminhos: string[]) {
  if (!caminhos.length) return;
  const apagados = dados(await balde().remove(caminhos));
  if (apagados.length >= caminhos.length) return;
  const restam = new Set(await naPasta(pasta));
  if (caminhos.some((c) => restam.has(c))) throw new ErroAmigavel('Não foi possível apagar os arquivos. Nada mais foi apagado; tente de novo.');
}

/** Antes de apagar a ata: tira do Storage tudo o que é dela, inclusive sobras de envios incompletos. */
export async function esvaziarPasta(ataId: string, pasta: string) {
  const linhas = dados(await supabase().from('ata_arquivos').select('caminho_storage').eq('ata_id', ataId)) as { caminho_storage: string }[];
  await apagarDoStorage(pasta, [...new Set([...linhas.map((l) => l.caminho_storage), ...(await naPasta(pasta))])]);
}

async function link(caminho: string, baixarComo?: string) {
  return dados(await balde().createSignedUrl(caminho, VALIDADE, baixarComo ? { download: baixarComo } : undefined)).signedUrl;
}

export function secaoAnexos(ataId: string, pasta: string, podeMudar: boolean) {
  const lista = h('ul', { class: 'anexos' });
  const contagem = h('span', { class: 'suave' });
  const andamento = h('div', { class: 'envios', 'aria-live': 'polite' });
  const secao = h('section', { class: 'cartao anexos-caixa', 'aria-labelledby': 'titulo-anexos' },
    h('div', { class: 'anexos-topo' }, h('h2', { id: 'titulo-anexos' }, 'Ata em papel'), contagem));

  async function listar() {
    const arquivos = dados(await supabase().from('ata_arquivos').select('*').eq('ata_id', ataId).order('criado_em')) as Arquivo[];
    contagem.textContent = arquivos.length ? `${arquivos.length} ${arquivos.length > 1 ? 'arquivos' : 'arquivo'}` : '';
    // HEIC não aparece na maioria dos navegadores: fica com o rótulo do tipo.
    const fotos = arquivos.filter((a) => /^image\/(jpeg|png|webp)$/.test(a.tipo_mime)).map((a) => a.caminho_storage);
    const miniaturas = new Map<string, string>();
    if (fotos.length) {
      const r = await balde().createSignedUrls(fotos, VALIDADE);
      for (const m of r.data ?? []) if (m.signedUrl && m.path) miniaturas.set(m.path, m.signedUrl);
    }
    if (!arquivos.length) return lista.replaceChildren(h('li', { class: 'anexos-vazio' }, podeMudar ? 'Nenhum arquivo ainda. Tire uma foto da ata assinada ou envie o PDF.' : 'Nenhum arquivo foi enviado.'));
    lista.replaceChildren(...arquivos.map((a) => {
      const tipo = a.nome_original.split('.').pop()?.slice(0, 4).toUpperCase() || 'ARQ';
      const url = miniaturas.get(a.caminho_storage);
      const figura = h('span', { class: 'miniatura', 'aria-hidden': 'true' }, url ? h('img', { src: url, alt: '' }) : tipo);
      figura.querySelector('img')?.addEventListener('error', () => figura.replaceChildren(tipo));
      return h('li', { class: 'anexo' },
        figura,
        h('div', { class: 'anexo-dados' },
          h('strong', {}, a.nome_original),
          h('span', { class: 'suave' }, tamanho(a.tamanho_bytes))),
        h('div', { class: 'acoes' },
          acao('Abrir', async () => {
            // A aba é aberta antes da espera, senão o celular bloqueia.
            const aba = window.open('', '_blank');
            try {
              const endereco = await link(a.caminho_storage);
              if (aba) { aba.opener = null; aba.location.replace(endereco); } else location.assign(endereco);
            } catch (erro) { aba?.close(); throw erro; }
            await listar();
          }, { descricao: `Abrir ${a.nome_original}` }),
          acao('Baixar', async () => {
            h('a', { href: await link(a.caminho_storage, a.nome_original), download: a.nome_original }).click();
            await listar();
          }, { descricao: `Baixar ${a.nome_original}` }),
          podeMudar && acao('Apagar', async () => {
            await apagarDoStorage(pasta, [a.caminho_storage]);
            alterou(await supabase().from('ata_arquivos').delete().eq('id', a.id).select('id'));
            await listar();
            avisar('Arquivo apagado.');
          }, { classe: 'mini perigo', descricao: `Apagar ${a.nome_original}`, confirmar: `Apagar o arquivo "${a.nome_original}"? Não é possível desfazer.` })));
    }));
  }

  if (podeMudar) {
    const erros = h('ul', { class: 'envio-erros', role: 'alert' });
    const escolher = h('input', { type: 'file', accept: ACEITA, multiple: true, class: 'so-leitor', tabindex: -1 });
    // `capture` abre direto a câmera; por isso é um campo separado do de escolher arquivo.
    const camera = h('input', { type: 'file', accept: 'image/*', capture: 'environment', class: 'so-leitor', tabindex: -1 });
    const botoes = [
      h('button', { type: 'button', class: 'botao botao-enviar', onclick: () => escolher.click() }, 'Enviar foto ou PDF'),
      h('button', { type: 'button', class: 'botao botao-contorno so-toque', onclick: () => camera.click() }, 'Tirar foto agora'),
    ];

    const enviar = async (entrada: HTMLInputElement) => {
      const escolhidos = [...(entrada.files ?? [])];
      entrada.value = '';
      erros.replaceChildren();
      avisar('');
      for (const b of botoes) b.disabled = true;
      let certos = 0;
      for (const arquivo of escolhidos) {
        const barra = h('progress', { max: 100, value: 0 });
        const quanto = h('span', {}, '0%');
        const linha = h('label', { class: 'envio' }, h('span', { class: 'envio-nome' }, `Enviando ${arquivo.name}`), quanto, barra);
        try {
          const { mime, ext } = conferir(arquivo);
          andamento.append(linha);
          const caminho = `${pasta}/${crypto.randomUUID()}.${ext}`;
          await subir(caminho, arquivo, mime, (f) => { barra.value = Math.round(f * 100); quanto.textContent = `${barra.value}%`; });
          const registro = await supabase().from('ata_arquivos').insert({ ata_id: ataId, caminho_storage: caminho, nome_original: arquivo.name.slice(0, 200), tipo_mime: mime, tamanho_bytes: arquivo.size });
          if (registro.error) {
            await balde().remove([caminho]); // não deixa arquivo sem registro
            throw registro.error;
          }
          certos++;
        } catch (erro) {
          erros.append(h('li', {}, mensagem(erro)));
        }
        linha.remove();
      }
      for (const b of botoes) b.disabled = false;
      if (certos) avisar(certos > 1 ? `${certos} arquivos enviados.` : 'Arquivo enviado.');
      await listar().catch((erro) => avisar(mensagem(erro), true));
    };
    escolher.addEventListener('change', () => void enviar(escolher));
    camera.addEventListener('change', () => void enviar(camera));

    secao.append(
      h('div', { class: 'enviar' }, ...botoes, h('p', { class: 'dica' }, 'Foto (JPG, PNG, HEIC, WEBP) ou PDF, até 20 MB cada.'), escolher, camera),
      andamento, erros);
  } else {
    secao.append(h('p', {}, selo('Só para leitura', 'neutro')));
  }
  secao.append(lista);
  return { secao, listar };
}
