// =====================================================================
// Suelos (gremio de instaladores de suelos) · Edge Function «archivos-suelos»
// ---------------------------------------------------------------------
// Única puerta para subir archivos al almacén «suelos» de autonomialab-db.
// Sustituye a «archivos-giralda» (carpeta renombrada a «suelos» el 28 nov 2026).
// La web y el panel nunca suben directamente: mandan aquí el archivo y esta
// función, con la clave secreta que solo existe dentro de Supabase:
//   1. comprueba de quién es la sesión (cabecera Authorization) y pregunta a la
//      base si puede subir ese tipo de archivo (public.archivo_permiso_suelos);
//   2. comprueba que el archivo es de verdad lo que dice ser (PDF o foto);
//   3. lo guarda con un nombre al azar (nunca se pisa uno anterior) y devuelve
//      su dirección pública.
//
// Petición: POST con el archivo en crudo como cuerpo y estas cabeceras:
//   x-tipo: pdf | foto_obra | foto_simulada | foto_simulador
//   Content-Type: application/pdf | image/jpeg | image/png | image/webp
//   Authorization: Bearer <sesión de Supabase>   (no hace falta en foto_simulador)
//   x-negocio: slug del negocio (solo en foto_simulador, la subida pública)
// Respuesta: { url }  ·  o { codigo } con el error (SESION_CADUCADA, SIN_PERMISO…)
//
// SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY los pone Supabase solo.
// Desplegar con verify_jwt = false: la sesión se comprueba aquí mismo.
// =====================================================================

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'content-type, apikey, authorization, x-client-info, x-tipo, x-negocio',
  'Access-Control-Max-Age': '86400',
};
const MAX_BYTES = 5 * 1024 * 1024; // 5 MB (el panel y el simulador reducen las fotos antes de subirlas)
const BUCKET = 'suelos';

const TIPOS: Record<string, { carpeta: string; mimes: string[]; publico?: boolean }> = {
  pdf: { carpeta: 'presupuestos', mimes: ['application/pdf'] },
  foto_obra: { carpeta: 'obras', mimes: ['image/jpeg', 'image/png', 'image/webp'] },
  foto_simulada: { carpeta: 'simulaciones', mimes: ['image/jpeg', 'image/png', 'image/webp'] },
  foto_simulador: { carpeta: 'simulador', mimes: ['image/jpeg', 'image/png', 'image/webp'], publico: true },
};
const EXTENSION: Record<string, string> = {
  'application/pdf': 'pdf', 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp',
};

function respuesta(status: number, cuerpo: unknown) {
  return new Response(JSON.stringify(cuerpo), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}
function fallo(codigo: string, status = 400) { return respuesta(status, { codigo }); }

// ¿El contenido empieza como el tipo que dice ser?
function esDelTipo(b: Uint8Array, mime: string): boolean {
  if (b.length < 16) return false;
  if (mime === 'application/pdf') return b[0] === 0x25 && b[1] === 0x50 && b[2] === 0x44 && b[3] === 0x46; // %PDF
  if (mime === 'image/jpeg') return b[0] === 0xFF && b[1] === 0xD8 && b[2] === 0xFF;
  if (mime === 'image/png') return b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4E && b[3] === 0x47;
  if (mime === 'image/webp') return b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 && b[8] === 0x57 && b[9] === 0x45;
  return false;
}

// De quién es la sesión que manda la web (o '' si no hay o no vale).
async function quien(req: Request, url: string, clave: string): Promise<string> {
  const m = (req.headers.get('authorization') || '').match(/^Bearer\s+(\S+)$/i);
  if (!m || m[1] === clave || m[1].startsWith('sb_')) return '';
  try {
    const r = await fetch(url + '/auth/v1/user', { headers: { apikey: clave, Authorization: 'Bearer ' + m[1] } });
    if (!r.ok) return '';
    const u = await r.json();
    return u && typeof u.id === 'string' && /^[0-9a-f-]{36}$/.test(u.id) ? u.id : '';
  } catch (_) {
    return '';
  }
}

async function permiso(url: string, clave: string, auth: string | null, tipo: string, slug: string | null): Promise<number> {
  const r = await fetch(url + '/rest/v1/rpc/archivo_permiso_suelos', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: clave, Authorization: 'Bearer ' + clave },
    body: JSON.stringify({ p_auth: auth, p_tipo: tipo, p_slug: slug }),
  });
  const texto = await r.text();
  if (!r.ok) {
    let codigo = 'ERROR_SERVIDOR';
    try { const m = String(JSON.parse(texto).message || ''); if (/^[A-Z_]+$/.test(m)) codigo = m; } catch (_) { /* sin JSON */ }
    if (codigo === 'ERROR_SERVIDOR') console.error('archivo_permiso_suelos', r.status, texto);
    throw new Error(codigo);
  }
  return Number(JSON.parse(texto));
}

function azar() {
  const b = new Uint8Array(12);
  crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}

export async function atender(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return fallo('METODO', 405);

  const url = Deno.env.get('SUPABASE_URL');
  const clave = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !clave) { console.error('Faltan SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY'); return fallo('ERROR_SERVIDOR', 500); }

  const tipo = (req.headers.get('x-tipo') || '').trim();
  const def = TIPOS[tipo];
  if (!def) return fallo('FALTAN_DATOS');
  const mime = (req.headers.get('content-type') || '').split(';')[0].trim().toLowerCase();
  if (!def.mimes.includes(mime)) return fallo('ARCHIVO_NO_VALIDO');

  const largo = Number(req.headers.get('content-length') || '0');
  if (largo > MAX_BYTES) return fallo('ARCHIVO_GRANDE', 413);
  let bytes: Uint8Array;
  try { bytes = new Uint8Array(await req.arrayBuffer()); } catch (_) { return fallo('FALTAN_DATOS'); }
  if (bytes.length > MAX_BYTES) return fallo('ARCHIVO_GRANDE', 413);
  if (!esDelTipo(bytes, mime)) return fallo('ARCHIVO_NO_VALIDO');

  let auth: string | null = null;
  if (!def.publico) {
    auth = await quien(req, url, clave);
    if (!auth) return fallo('SESION_CADUCADA', 401);
  }

  try {
    const slug = def.publico ? (req.headers.get('x-negocio') || '').trim().toLowerCase().slice(0, 40) : null;
    const negocio = await permiso(url, clave, auth, tipo, slug);
    const ruta = `${def.carpeta}/${negocio}-${azar()}.${EXTENSION[mime]}`;
    const r = await fetch(`${url}/storage/v1/object/${BUCKET}/${ruta}`, {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + clave, apikey: clave, 'Content-Type': mime, 'Cache-Control': '31536000', 'x-upsert': 'false' },
      body: bytes,
    });
    if (!r.ok) { console.error('Storage', r.status, await r.text()); return fallo('ERROR_SERVIDOR', 500); }
    return respuesta(200, { url: `${url}/storage/v1/object/public/${BUCKET}/${ruta}` });
  } catch (e) {
    const codigo = e instanceof Error ? e.message : 'ERROR_SERVIDOR';
    return fallo(codigo, codigo === 'ERROR_SERVIDOR' ? 500 : (codigo === 'SESION_CADUCADA' ? 401 : 403));
  }
}

Deno.serve(atender);
