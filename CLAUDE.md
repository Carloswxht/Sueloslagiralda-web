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
- Trabajo solo con GitHub y la base de datos (ya no uso Cloudflare). La web se publica desde la rama `main` en mi dominio **sueloslagiralda.es** (dominio comprado en DonDominio). **Nunca subas nada a `main` sin que yo lo apruebe.** Trabaja siempre en una rama aparte y avísame para que yo diga cuándo fusionar.
- Base de datos: Supabase **autonomialab-db** (id `dorunbacwnkwdatfscri`), mi base unificada de todos los proyectos. Suelos La Giralda vive en el esquema **`giralda`** y está dado de alta en `comun.negocios` (slug `suelos-la-giralda`, tipo `giralda`). Sigue el mismo patrón que `gymbro` y `multibar`:
  - Las tablas (`leads_giralda`, `clientes_giralda`, `proyectos_giralda`, `abonos_giralda`, `gastos_giralda`, `fotos_obra_giralda`, `pendientes_giralda`, `pdf_historial_giralda`, `lead_pdf_historial_giralda`, `proyecto_historial_giralda`, `ajustes_giralda`, `roles_giralda`, `miembros_giralda`) están **cerradas**: nadie las lee ni las escribe directamente.
  - Todo pasa por funciones seguras `public.*_giralda` que comprueban la sesión y los permisos del rol: `yo_giralda`, `listar_giralda`, `crear_giralda`, `actualizar_giralda`, `borrar_giralda`, `equipo_giralda`, `cambiar_rol_giralda`, `registrar_giralda`, `crear_lead_giralda`, `simulacion_giralda`. El SQL está en `supabase/giralda/`.
  - En `panel.html`, `dbFetch()` traduce las consultas de siempre (`/rest/v1/tabla?col=eq.valor`) a esas funciones, y `subirArchivo()` sube PDFs y fotos.
  - Archivos: almacén `giralda` (público para leer). Solo se sube por la Edge Function **`archivos-giralda`**.
  - Simulador: **manual**. El cliente sube su foto desde `simulador.html`; yo hago la simulación a mano en Gemini (el panel copia la instrucción y abre Gemini) y subo el resultado desde la ficha del lead. Así no gasto nada y tengo trato directo con el cliente. La Edge Function `simulacion-giralda` (Gemini automático) existe pero no se usa. El código de las Edge Functions está en `supabase/functions/`.
- El panel usa Supabase Auth con roles y permisos. Las cuentas viven en `comun.usuarios` (un correo = una cuenta en toda autonomialab-db) y el equipo en `giralda.miembros_giralda`. **No elimines ni cambies el login.** Mi cuenta de dueño es backupwxht@gmail.com.
- La llave pública (publishable) de Supabase va en el código a propósito: es segura porque las tablas están cerradas y todo pasa por funciones que comprueban permisos.
- Clientes: se identifican por teléfono normalizado (solo dígitos y sin el prefijo 34). La base enlaza sola cada lead y cada proyecto con su cliente al guardarlos (disparador `enlazar_cliente`).
- La base antigua (proyecto "Suelos la Giralda", id `abrumjkwcwsftdgcruvr`) queda parada como respaldo. No la borres sin preguntarme.

## Archivos

- `index.html` — web pública: hero, asesor de suelo (quiz), cuestionario de presupuesto, servicios, proceso, contacto/visita técnica, quiénes somos, antes/después, opiniones, FAQ. Los formularios guardan en `leads`. Las fotos de materiales van incrustadas en base64 (por eso pesa tanto).
- `hero-suelo.jpg` — foto de fondo del hero de `index.html`. Se usa.
- `simulador.html` — el cliente sube una foto de su habitación (Edge Function `archivos-giralda`) y se crea un lead con `formulario: 'Simulador'`.
- `simulacion.html` — página que ve el cliente con su resultado (`?id=<resultado_token>`); el panel genera ese enlace. Tiene `noindex`, déjalo así.
- `panel.html` — mi panel de gestión (instalable como app: `manifest.json` + `service-worker.js` + `icons/`).
- `resultado.html` y `simulacion-suelo.html` — copias antiguas de `simulacion.html`, sin uso (pendiente de que yo apruebe borrarlas).
- `functions/api/generar-simulacion.js` — obsoleto (sustituido por la Edge Function `simulacion-giralda`).
- `supabase/` — SQL del esquema `giralda` y código de las Edge Functions.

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

Si un cambio necesita tocar Supabase, escribe el SQL exacto y completo en `supabase/giralda/` y explícamelo. Márcamelo como **PASO OBLIGATORIO**, nunca de pasada. Solo lo aplicas tú (con la conexión a Supabase de la sesión) cuando yo te diga "aplícalo"; si no, dame los pasos para pegarlo yo (Supabase → SQL Editor → New query → Run).

## Estado y datos

- Casi todos los leads actuales son pruebas que hice yo con mi teléfono 605288673 (nombres como "Nombre 300"). Los datos reales son pocos. No borres nada de la base de datos sin preguntarme.
- Pendiente: el enlace de reseña de Google en el panel es un marcador (`[ENLACE PENDIENTE]`).
- Pendiente: el iframe de avisos del panel apunta a una URL de ejemplo (`tu-dominio-ia-partner`).
- autonomialab-db está en plan gratuito. No me preocupa la pausa por inactividad (con tantos proyectos siempre hay movimiento). Copia de seguridad: pendiente de decidir.
