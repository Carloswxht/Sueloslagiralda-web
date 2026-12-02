// =====================================================================
// Suelos · Edge Function «aviso-lead-suelos» (panel v2.27)
// ---------------------------------------------------------------------
// La llama la base (disparador aviso_lead_despues, con pg_net) cuando entra un lead de un cliente.
// Pide a la base los datos del lead y los móviles del equipo que han activado los avisos
// (public.datos_aviso_lead_suelos, solo service_role; marca el lead como avisado una sola vez)
// y manda a cada móvil una notificación (Web Push), que el service worker del panel enseña.
// Cualquiera puede llamarla, pero solo avisa de leads reales, recientes y sin avisar: llamarla
// a mano no sirve para nada más. No devuelve datos.
//
// Claves (VAPID): la pública va aquí y en el panel (es pública por diseño). La privada está en el
// Vault de Supabase («vapid_privada_suelos») y la entrega datos_aviso_lead_suelos: no está en el código.
// SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY los pone Supabase solo. Desplegar con verify_jwt = false.
// =====================================================================

import webpush from "npm:web-push@3.6.7";

const VAPID_PUBLICA = "BDxny2IDJLjX2X4dEz7VrqcBU8L464z1eo5dGfTSWGFx0eLr8ShPrNUSEi_qGP75fVQsQ-A8eUyOBRnHu3KNzj4";
const CONTACTO = "mailto:avisos@autonomialab.com";

type Lead = { id: number; formulario?: string; nombre?: string; zona?: string; material?: string; metros?: string; plazo?: string };
type Suscripcion = { endpoint: string; p256dh: string; auth: string };

function json(status: number, cuerpo: unknown) {
  return new Response(JSON.stringify(cuerpo), { status, headers: { "Content-Type": "application/json" } });
}

async function rpc(nombre: string, params: unknown) {
  const url = Deno.env.get("SUPABASE_URL")!;
  const clave = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const r = await fetch(`${url}/rest/v1/rpc/${nombre}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: clave, Authorization: "Bearer " + clave },
    body: JSON.stringify(params),
  });
  if (!r.ok) throw new Error(`${nombre} ${r.status} ${await r.text()}`);
  const t = await r.text();
  return t ? JSON.parse(t) : null;
}

// Texto de la notificación según lo que pidió el cliente.
export function textoAviso(l: Lead): { titulo: string; cuerpo: string } {
  const nombre = (l.nombre || "").trim() && l.nombre !== "(no indicado)" ? (l.nombre || "").trim() : "un cliente";
  const f = (l.formulario || "").toLowerCase();
  let titulo = `🆕 Nuevo lead · ${nombre}`;
  const partes: string[] = [];
  if (f.includes("simul")) {
    titulo = `📷 Nueva simulación · ${nombre}`;
    partes.push("Ha mandado una foto de su suelo");
    if (l.plazo) partes.push(l.plazo);
  } else if (f.includes("visita")) {
    titulo = `📍 Nueva visita técnica · ${nombre}`;
    if (l.zona) partes.push("Zona: " + l.zona);
  } else if (f.includes("presu")) {
    titulo = `🧾 Nuevo presupuesto · ${nombre}`;
    if (l.material) partes.push(l.material);
    if (l.metros) partes.push(`${l.metros} m²`);
  } else {
    if (l.formulario) partes.push(l.formulario);
  }
  partes.push("Toca para verlo");
  return { titulo, cuerpo: partes.join(" · ") };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { ok: false });
  let leadId = 0;
  try {
    const cuerpo = await req.json();
    leadId = Number(cuerpo && cuerpo.lead_id);
  } catch { /* nada */ }
  if (!Number.isInteger(leadId) || leadId <= 0) return json(400, { ok: false });

  try {
    const datos = await rpc("datos_aviso_lead_suelos", { p_lead_id: leadId });
    if (!datos) return json(200, { ok: true, enviados: 0 }); // ya avisado, viejo o inexistente
    const subs: Suscripcion[] = Array.isArray(datos.suscripciones) ? datos.suscripciones : [];
    if (!subs.length) return json(200, { ok: true, enviados: 0 });
    if (!datos.vapid_privada) throw new Error("Falta la clave vapid_privada_suelos en el Vault");

    webpush.setVapidDetails(CONTACTO, VAPID_PUBLICA, datos.vapid_privada);
    const { titulo, cuerpo } = textoAviso(datos.lead as Lead);
    const carga = JSON.stringify({
      titulo,
      cuerpo,
      negocio: datos.negocio || "",
      url: "panel.html#leads",
      lead_id: datos.lead.id,
      etiqueta: "lead-" + datos.lead.id,
    });

    const caducadas: string[] = [];
    let enviados = 0;
    await Promise.all(subs.map(async (s) => {
      try {
        await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, carga, { TTL: 60 * 60 * 24, urgency: "high" });
        enviados++;
      } catch (e) {
        const codigo = (e as { statusCode?: number }).statusCode;
        if (codigo === 404 || codigo === 410) caducadas.push(s.endpoint); // el móvil ya no acepta avisos
        else console.error("aviso", codigo, (e as Error).message);
      }
    }));
    if (caducadas.length) await rpc("quitar_suscripciones_push_suelos", { p_endpoints: caducadas });
    return json(200, { ok: true, enviados });
  } catch (e) {
    console.error("aviso-lead-suelos", e);
    return json(500, { ok: false });
  }
});
