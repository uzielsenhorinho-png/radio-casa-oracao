/** Ajustes comuns das fotos grandes: AVIF/WEBP em vários tamanhos, com JPG de reserva. */
import type { ImageOutputFormat } from 'astro';

export const foto: { formats: ImageOutputFormat[]; fallbackFormat: ImageOutputFormat; widths: number[]; quality: number } = {
  formats: ['avif', 'webp'], fallbackFormat: 'jpg', widths: [480, 768, 1024, 1280], quality: 62,
};
