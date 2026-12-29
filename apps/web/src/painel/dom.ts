/** Montagem de telas sem innerHTML: todo texto do banco entra como texto, nunca como HTML. */
type Filho = Node | string | number | null | undefined | false;
type Atributos = Record<string, unknown>;

export function h<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  atributos: Atributos = {},
  ...filhos: (Filho | Filho[])[]
): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  const depois: [string, unknown][] = [];
  for (const [nome, valor] of Object.entries(atributos)) {
    if (valor === undefined || valor === null || valor === false) continue;
    if (nome.startsWith('on') && typeof valor === 'function') el.addEventListener(nome.slice(2), valor as EventListener);
    else if (nome === 'value') depois.push([nome, valor]);
    else el.setAttribute(nome, valor === true ? '' : String(valor));
  }
  el.append(...filhos.flat().filter((f): f is Node | string | number => f !== null && f !== undefined && f !== false).map((f) => (typeof f === 'number' ? String(f) : f)));
  // O valor de um <select> só pode ser definido depois de as opções existirem.
  for (const [nome, valor] of depois) (el as unknown as Record<string, unknown>)[nome] = valor;
  return el;
}

let contador = 0;

/** Rótulo + controle + dica opcional, ligados para leitores de tela. */
export function campo(rotulo: string, controle: HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement, dica?: string) {
  controle.id ||= `c${++contador}`;
  const idDica = dica ? `${controle.id}-dica` : undefined;
  if (idDica) controle.setAttribute('aria-describedby', idDica);
  return h('div', { class: 'campo' },
    h('label', { for: controle.id }, rotulo),
    controle,
    dica && h('p', { class: 'dica', id: idDica }, dica));
}

export function marcacao(nome: string, valor: string, rotulo: string, marcado = false) {
  const caixa = h('input', { type: 'checkbox', name: nome, value: valor });
  caixa.checked = marcado;
  return h('label', { class: 'marcacao' }, caixa, h('span', {}, rotulo));
}

export function opcoes(itens: { valor: string; rotulo: string }[]) {
  return itens.map((i) => h('option', { value: i.valor }, i.rotulo));
}

export function vazio(titulo: string, texto: string) {
  return h('div', { class: 'vazio' }, h('h2', {}, titulo), h('p', {}, texto));
}

export const selo = (texto: string, tipo: 'ok' | 'erro' | 'alerta' | 'neutro' = 'neutro') =>
  h('span', { class: `etq etq-${tipo}` }, texto);
