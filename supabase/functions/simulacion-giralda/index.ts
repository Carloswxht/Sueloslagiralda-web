// =====================================================================
// Suelos La Giralda · Edge Function «simulacion-giralda»
// ---------------------------------------------------------------------
// Sustituye al antiguo Worker de Cloudflare «generar-simulacion».
// El panel le manda { fotoUrl, material } con la sesión de Supabase. Aquí:
//   1. se comprueba que la sesión es de alguien del equipo con permiso para
//      gestionar leads (public.archivo_permiso_giralda, tipo «foto_simulada»);
//   2. se descarga la foto del cliente (solo del almacén «giralda» de esta base);
//   3. se pide a Gemini que cambie únicamente el suelo;
//   4. se guarda el resultado en el almacén y se devuelve { fotoResultadoUrl, token }.
//
// Secretos (Supabase → Edge Functions → Secrets; nunca en el repositorio):
//   GEMINI_API_KEY   clave de la API de Gemini (Google AI Studio / Google Cloud)
//   GEMINI_MODELO    opcional; por defecto gemini-3.1-flash-image-preview
// SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY los pone Supabase solo.
// Desplegar con verify_jwt = false: la sesión se comprueba aquí mismo.
// =====================================================================

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'content-type, apikey, authorization, x-client-info',
  'Access-Control-Max-Age': '86400',
};
const BUCKET = 'giralda';
const MAX_FOTO = 8 * 1024 * 1024;

function respuesta(status: number, cuerpo: unknown) {
  return new Response(JSON.stringify(cuerpo), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}
function fallo(error: string, status = 400) { return respuesta(status, { error }); }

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

function aBase64(bytes: Uint8Array): string {
  let binario = '';
  for (let i = 0; i < bytes.length; i += 0x8000) binario += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(binario);
}

// Código corto sin 0/O/1/l/i, igual que el resto de la app.
function codigoCorto(longitud: number): string {
  const letras = 'abcdefghjkmnpqrstuvwxyz23456789';
  const b = new Uint32Array(longitud);
  crypto.getRandomValues(b);
  return Array.from(b, (x) => letras[x % letras.length]).join('');
}

const MATERIALES = [
  'tarima laminada', 'tarima vinílica LVT', 'tarima vinílica SPC', 'tarima multicapa',
  'tarima de madera maciza', 'tarima exterior WPC',
];

export async function atender(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return fallo('Método no permitido.', 405);

  const url = Deno.env.get('SUPABASE_URL');
  const clave = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const gemini = Deno.env.get('GEMINI_API_KEY');
  const modelo = Deno.env.get('GEMINI_MODELO') || 'gemini-3.1-flash-image-preview';
  if (!url || !clave) return fallo('Falta configuración del servidor.', 500);
  if (!gemini) return fallo('Falta guardar la clave de Gemini en Supabase (secreto GEMINI_API_KEY).', 500);

  let datos: { fotoUrl?: unknown; material?: unknown };
  try { datos = await req.json(); } catch (_) { return fallo('Faltan datos para generar la simulación.'); }
  const fotoUrl = typeof datos.fotoUrl === 'string' ? datos.fotoUrl : '';
  const material = typeof datos.material === 'string' ? datos.material : '';
  const prefijo = `${url}/storage/v1/object/public/${BUCKET}/`;
  if (!fotoUrl.startsWith(prefijo) || !/^[A-Za-z0-9:/._-]+$/.test(fotoUrl)) return fallo('La foto no es de este panel.');
  if (!MATERIALES.includes(material)) return fallo('Material no válido.');

  // 1. Sesión y permiso
  const auth = await quien(req, url, clave);
  if (!auth) return fallo('Tu sesión ha caducado. Vuelve a entrar.', 401);
  const rp = await fetch(url + '/rest/v1/rpc/archivo_permiso_giralda', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: clave, Authorization: 'Bearer ' + clave },
    body: JSON.stringify({ p_auth: auth, p_tipo: 'foto_simulada' }),
  });
  if (!rp.ok) return fallo('No tienes permiso para generar simulaciones.', 403);
  const negocio = Number(await rp.json());

  try {
    // 2. Foto original del cliente
    const rf = await fetch(fotoUrl);
    if (!rf.ok) return fallo('No se pudo leer la foto original del cliente.');
    const foto = new Uint8Array(await rf.arrayBuffer());
    if (foto.length > MAX_FOTO) return fallo('La foto original es demasiado grande.');
    const mime = (rf.headers.get('content-type') || 'image/jpeg').split(';')[0];

    // 3. Gemini: cambiar solo el suelo
    const prompt = `Reemplaza únicamente el suelo de esta fotografía por ${material}, manteniendo exactamente iguales las paredes, los muebles, la iluminación, la perspectiva y todo lo demás de la habitación. El resultado debe ser fotorrealista. El suelo nuevo debe llenar por completo el área visible de suelo, sin bordes, marcos ni márgenes en blanco alrededor de la imagen generada.`;
    const rg = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(modelo)}:generateContent`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': gemini },
      body: JSON.stringify({ contents: [{ role: 'user', parts: [{ inlineData: { mimeType: mime, data: aBase64(foto) } }, { text: prompt }] }] }),
    });
    if (!rg.ok) {
      const texto = await rg.text();
      console.error('Gemini', rg.status, texto);
      if (rg.status === 429) return fallo('Gemini ha llegado a su límite de uso (error 429). Revisa la facturación de Google Cloud.', 502);
      return fallo('Gemini no pudo generar la imagen. Inténtalo de nuevo en un rato.', 502);
    }
    const g = await rg.json();
    const partes = g?.candidates?.[0]?.content?.parts || [];
    const imagen = partes.find((p: { inlineData?: { data?: string } }) => p.inlineData?.data);
    if (!imagen) return fallo('Gemini no devolvió ninguna imagen. Prueba con otra foto.', 502);
    const salidaMime = imagen.inlineData.mimeType || 'image/png';
    const extension = salidaMime.includes('png') ? 'png' : salidaMime.includes('webp') ? 'webp' : 'jpg';
    const salida = Uint8Array.from(atob(imagen.inlineData.data), (c) => c.charCodeAt(0));

    // 4. Guardar el resultado
    const token = codigoCorto(10);
    const ruta = `simulaciones/${negocio}-${token}.${extension}`;
    const rs = await fetch(`${url}/storage/v1/object/${BUCKET}/${ruta}`, {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + clave, apikey: clave, 'Content-Type': salidaMime, 'x-upsert': 'false' },
      body: salida,
    });
    if (!rs.ok) { console.error('Storage', rs.status, await rs.text()); return fallo('La imagen se generó, pero no se pudo guardar.', 502); }
    return respuesta(200, { fotoResultadoUrl: `${url}/storage/v1/object/public/${BUCKET}/${ruta}`, token });
  } catch (e) {
    console.error('simulacion-giralda', e);
    return fallo('Error inesperado al generar la simulación.', 500);
  }
}

Deno.serve(atender);
