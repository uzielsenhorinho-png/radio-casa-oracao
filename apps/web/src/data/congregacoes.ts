// exemplo — será substituído pelo banco
// A lista fica vazia até a igreja cadastrar os dados reais.

export interface Congregacao {
  nome: string;
  cidade: string;
  endereco: string;
}

export const congregacoes: readonly Congregacao[] = [];

/** Cidades informadas pela igreja. Os endereços ainda serão enviados. */
export const cidades: readonly { nome: string; uf: string; nota?: string }[] = [
  { nome: 'Alvorada', uf: 'RS', nota: 'Sede' },
  { nome: 'Porto Alegre', uf: 'RS' },
  { nome: 'Viamão', uf: 'RS' },
  { nome: 'Canoas', uf: 'RS' },
  { nome: 'Gravataí', uf: 'RS' },
  { nome: 'Sapiranga', uf: 'RS' },
  { nome: 'Estância Velha', uf: 'RS' },
  { nome: 'Santa Catarina', uf: 'SC', nota: 'Cidade a confirmar' },
];
