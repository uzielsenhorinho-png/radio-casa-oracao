import type { Desenhar } from '../iniciar';
import { supabase } from '../supabase';
import { dados } from '../erros';
import { h, selo, vazio } from '../dom';

interface Linha { id: number; usuario_id: string | null; tabela: string; acao: string; antes: Record<string, unknown> | null; depois: Record<string, unknown> | null; quando: string }

const TABELAS: Record<string, string> = {
  congregacoes: 'Congregação', regioes: 'Região', perfis: 'Pessoa', vinculos: 'Função de pessoa', vinculos_regiao: 'Pastor de região',
  cargos: 'Cargo', cargos_modelo: 'Modelo de cargo', pessoa_cargos: 'Cargo de pessoa', avisos: 'Aviso', cultos: 'Culto', escalas: 'Escala',
  escala_participantes: 'Pessoa na escala', radio_programas: 'Programa da rádio', config_site: 'Configuração do site', atas: 'Ata', ata_arquivos: 'Arquivo de ata',
};
const ACOES: Record<string, [string, 'ok' | 'erro' | 'alerta']> = { INSERT: ['Criou', 'ok'], UPDATE: ['Alterou', 'alerta'], DELETE: ['Apagou', 'erro'] };
const QUANDO = new Intl.DateTimeFormat('pt-BR', { dateStyle: 'short', timeStyle: 'short' });
const IGNORAR = new Set(['id', 'criado_em', 'atualizado_em']);
const CAMPOS: Record<string, string> = {
  nome: 'Nome', titulo: 'Título', cidade: 'Cidade', endereco: 'Endereço', sede: 'Sede', ativa: 'Em funcionamento', ativo: 'Ativo',
  publicada: 'Aparece no site', publico: 'Aparece no site', descricao: 'Descrição', texto: 'Texto', data: 'Data', hora: 'Horário',
  local: 'Local', observacao: 'Orientações', funcao: 'Função', papel: 'Função', confirmacao: 'Resposta', telefone: 'Telefone',
  aprovada: 'Aprovada', tipo: 'Tipo', participantes: 'Participantes', destinatarios: 'Quem recebe', dia_semana: 'Dia da semana',
};
const valor = (v: unknown) => (v === null || v === undefined || v === '' ? '—' : typeof v === 'boolean' ? (v ? 'Sim' : 'Não') : typeof v === 'object' ? JSON.stringify(v) : String(v));

function mudancas({ antes, depois }: Linha) {
  const chaves = Object.keys({ ...antes, ...depois }).filter((k) => !IGNORAR.has(k) && JSON.stringify(antes?.[k]) !== JSON.stringify(depois?.[k]));
  return chaves.map((k) => h('li', {}, h('b', {}, `${CAMPOS[k] ?? k}: `), antes && depois ? `${valor(antes[k])} → ${valor(depois[k])}` : valor((depois ?? antes)?.[k])));
}

export const auditoria: Desenhar = async ({ alvo }) => {
  const sb = supabase();
  const [linhas, pessoas] = await Promise.all([
    sb.from('auditoria').select('id, usuario_id, tabela, acao, antes, depois, quando').order('quando', { ascending: false }).limit(100).then((r) => dados(r) as Linha[]),
    sb.from('perfis').select('id, nome').then((r) => dados(r) as { id: string; nome: string }[]),
  ]);
  const nome = new Map(pessoas.map((p) => [p.id, p.nome]));
  if (!linhas.length) return alvo.replaceChildren(vazio('Nada por aqui ainda', 'As alterações feitas no sistema aparecem aqui.'));

  alvo.replaceChildren(
    h('p', { class: 'suave' }, 'As 100 alterações mais recentes. Ninguém pode mudar ou apagar esta lista.'),
    h('ol', { class: 'lista' }, linhas.map((l) => {
      const [verbo, tipo] = ACOES[l.acao] ?? [l.acao, 'alerta'];
      const registro = l.depois ?? l.antes;
      const sobre = registro?.['nome'] ?? registro?.['titulo'];
      return h('li', { class: 'registro' },
        h('time', { datetime: l.quando }, QUANDO.format(new Date(l.quando))),
        h('div', {},
          h('p', {}, h('strong', {}, (l.usuario_id && nome.get(l.usuario_id)) || (l.usuario_id ? 'Pessoa desconhecida' : 'O próprio sistema'))),
          h('p', {}, selo(verbo, tipo), ` ${TABELAS[l.tabela] ?? l.tabela}`, sobre ? ` “${String(sobre)}”` : ''),
          h('details', {}, h('summary', {}, 'Ver detalhes'), h('ul', {}, mudancas(l)))));
    })));
};
