# CLAUDE.md — Suelos La Giralda

Soy Carlos, el dueño de Suelos La Giralda: instalo suelos (tarima, laminado, vinilo) en Sevilla. Este repositorio es mi web pública y mi panel de gestión. Lee esto entero antes de tocar nada.

## Cómo quiero que trabajes conmigo

- Respóndeme siempre en español, directo y sin rodeos.
- Trabajo solo desde el móvil Android. Cuando haya algo que tenga que hacer yo, explícamelo paso a paso, uno por uno.
- Cuando haya varias formas válidas de resolver algo, dame tu opinión honesta y una recomendación clara. No me devuelvas la pregunta sin más.
- Si te doy varias tareas, hazlas una por una. Al terminar cada una, repórtame lo que hiciste y espera mi confirmación antes de empezar la siguiente.
- No borres nada (ni archivos ni datos de la base) sin mi aprobación explícita.

## Arquitectura

- Cada página es un solo archivo HTML con su CSS y JS dentro. Sin frameworks ni build. No metas npm, bundlers ni librerías nuevas sin preguntarme.
- Cloudflare publica automáticamente lo que entra en la rama `main` en mi dominio **sueloslagiralda.es**. **Nunca subas nada a `main` sin que yo lo apruebe.** Trabaja siempre en una rama aparte y avísame para que yo diga cuándo fusionar.
- Base de datos: Supabase, proyecto "Suelos la Giralda", id `abrumjkwcwsftdgcruvr`. Tablas del esquema `public`: `leads`, `clientes`, `proyectos`, `abonos`, `gastos`, `fotos_obra`, `pendientes`, `pdf_historial`, `lead_pdf_historial`, `proyecto_historial`, `ajustes`, `roles`, `usuarios_perfil`. Buckets de Storage: `presupuestos-pdf` y `fotos-obra`.
- El panel usa Supabase Auth con roles y permisos (`usuarios_perfil` + `roles`). **No elimines ni cambies el login.**
- La llave pública (anon / publishable) de Supabase va en el código a propósito. Es seguro, no la saques ni me avises de ella.
- El simulador con IA (Gemini) funciona con mi Cloudflare Worker **"generar-simulacion"** (`https://generar-simulacion.carloswxht.workers.dev`), que llama el panel. La carpeta `functions/api/` del repositorio es obsoleta: no la uses como referencia.
- Clientes: se identifican por teléfono normalizado (`clientes.telefono_normalizado`: solo dígitos y sin el prefijo 34). La función `normalizarTelefono()` del panel hace eso. `leads.cliente_id` y `proyectos.cliente_id` apuntan a `clientes.id`.

## Archivos

- `index.html` — web pública: hero, asesor de suelo (quiz), cuestionario de presupuesto, servicios, proceso, contacto/visita técnica, quiénes somos, antes/después, opiniones, FAQ. Los formularios guardan en `leads`. Las fotos de materiales van incrustadas en base64 (por eso pesa tanto).
- `hero-suelo.jpg` — foto de fondo del hero de `index.html`. Se usa.
- `simulador.html` — el cliente sube una foto de su habitación; se guarda en `fotos-obra` y se crea un lead con `formulario: 'Simulador'`.
- `simulacion.html` — página que ve el cliente con su resultado (`?id=<resultado_token>`); el panel genera ese enlace. Tiene `noindex`, déjalo así.
- `panel.html` — mi panel de gestión (instalable como app: `manifest.json` + `service-worker.js` + `icons/`).
- `resultado.html` y `simulacion-suelo.html` — copias antiguas de `simulacion.html`, sin uso (pendiente de que yo apruebe borrarlas).
- `functions/api/generar-simulacion.js` — obsoleto (sustituido por el Worker).

## Dos puntos de vista que no se mezclan

- `panel.html` se diseña pensando en mí como dueño que lo usa cada día: rapidez, claridad y control del negocio.
- `index.html`, `simulador.html` y `simulacion.html` se diseñan pensando en un propietario andaluz que quiere reformar su suelo: confianza y claridad.

## Honestidad

Nunca muestres un material en un contexto donde no puede funcionar. Ejemplo: laminado en un baño, porque no resiste el agua. Lo mismo para recomendaciones, simulaciones, textos e imágenes.

## Mi marca

- Botones con esquinas de 2px.
- Color ocre `#C0932E`.
- Tipografías: Fraunces (títulos), Work Sans (cuerpo), IBM Plex Mono (números).

## Antes de cada entrega (obligatorio)

1. Valida la sintaxis de todo el JS de cada archivo tocado.
2. Comprueba que cada id usado en el JS (`getElementById`, `querySelector('#…')`) existe en el HTML (o se crea en una plantilla del propio JS).
3. Comprueba que las etiquetas HTML están balanceadas.
4. Confírmame explícitamente que lo hiciste y con qué resultado.

## Cambios en Supabase

Si un cambio necesita tocar Supabase, dame el SQL exacto y completo, con los pasos de dónde pegarlo (Supabase → SQL Editor → New query) y qué botón pulsar (Run). Márcamelo como **PASO OBLIGATORIO**, nunca de pasada. No ejecutes cambios en la base por tu cuenta.

## Estado y datos

- Casi todos los leads actuales son pruebas que hice yo con mi teléfono 605288673 (nombres como "Nombre 300"). Los datos reales son pocos. No borres nada de la base de datos sin preguntarme.
- Pendiente: el enlace de reseña de Google en el panel es un marcador (`[ENLACE PENDIENTE]`).
- Pendiente: el simulador dio error de cuota de Gemini (429); hay que revisar la facturación de Google Cloud.
- Pendiente: el iframe de avisos del panel apunta a una URL de ejemplo (`tu-dominio-ia-partner`).
- Mi proyecto gratuito de Supabase se pausa tras 7 días sin actividad. A medio plazo quiero valorar Supabase Pro.
- Idea futura, sin decidir: pasar esta base a mi base unificada `autonomialab-db` como esquema `giralda`. No lo hagas hasta que yo lo pida.
