/**
 * Endereços internos do site. A base vem do build (`--base /previa` na prévia, "/" na raiz),
 * então todo link ou redirecionamento interno deve passar por `caminho()`.
 */
const base = import.meta.env.BASE_URL.replace(/\/*$/, '/');

/** `caminho('/painel/')` vira "/previa/painel/" na prévia e continua "/painel/" na raiz. */
export const caminho = (destino = '/') => base + destino.replace(/^\/+/, '');

/** Build publicado fora da raiz é prévia: sem indexação e com faixa de aviso. */
export const previa = base !== '/';
