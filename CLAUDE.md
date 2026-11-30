# CLAUDE.md — Suelos La Giralda
@PLATAFORMA.md

Las bases comunes están en PLATAFORMA.md (copia de la maestra de Carloswxht/AutonomIA-Lab; no se cambia aquí). Si este archivo contradice a PLATAFORMA.md, gana PLATAFORMA.md.

- **Al empezar cada sesión:** comparar la versión de `PLATAFORMA.md` (hoy: **15, 25 oct 2026**) con la maestra (`https://raw.githubusercontent.com/Carloswxht/AutonomIA-Lab/main/PLATAFORMA.md`). Si la de aquí es más vieja, avisar a Carlos y copiar la maestra tal cual antes de trabajar.
- **Nunca editar `PLATAFORMA.md` aquí.** Si algo afecta a todos los productos, apuntarlo abajo en «Para llevar a las bases» y decirle a Carlos: «hay que llevarlo a las bases desde autonomialab».
- **Al terminar cada bloque de trabajo:** actualizar este archivo («Hecho», «Pendiente» y «Dónde lo dejamos»).

## Qué es y para quién
- **Suelos La Giralda** es el negocio de Carlos: instala suelos (tarima laminada, vinílica, multicapa, maciza y exterior) en Sevilla, sin obra.
- Dos públicos que **no se mezclan**:
  - **Web pública** (`index.html`, `simulador.html`, `simulacion.html`): un propietario andaluz que quiere reformar su suelo. Confianza y claridad.
  - **Panel** (`panel.html`): Carlos como dueño que lo usa cada día. Rapidez, claridad y control del negocio.
- **Honestidad:** nunca mostrar un material donde no puede funcionar (p. ej. laminado en un baño). Vale para recomendaciones, simulaciones, textos e imágenes.

## Pantallas
- `index.html`: portada, asesor de suelo (cuestionario), presupuesto, servicios, proceso, visita técnica, quiénes somos, por qué elegirnos y preguntas. (El «antes y después» y las opiniones se retiraron el 30 nov porque no eran reales: guardados en `archivo/secciones-retiradas/`; volver a ponerlos solo con fotos de obras y reseñas reales de Carlos.) Los formularios crean leads. Las fotos de materiales van dentro del archivo en base64 (por eso pesa ~860 KB).
- `simulador.html`: el cliente sube una foto de su habitación y deja su WhatsApp; se crea un lead «Simulador».
- `simulacion.html?id=<código>`: el cliente ve su antes y después. Lleva `noindex`: dejarlo así.
- `panel.html` (instalable como app: `manifest.json`, `service-worker.js`, `icons/`): entrar / registrarse / recuperar contraseña, Inicio, Leads, Presupuestador (PDF para el cliente e interno con margen), Proyectos y su ficha, Dinero (ingresos y gastos), Facturación e Informes, Fotos de obra, Pendientes, Ajustes (precios y márgenes) y Equipo (usuarios y roles con permisos).
- **Simulador manual:** Carlos hace la simulación él mismo en Gemini (el panel copia la instrucción con el material elegido y abre Gemini) y sube el resultado desde la ficha del lead. Así no gasta nada y tiene trato directo con el cliente.
- Sin uso, pendientes de que Carlos apruebe moverlos a archivo: `resultado.html`, `simulacion-suelo.html` (copias viejas de `simulacion.html`) y `functions/api/` (el antiguo Worker de Cloudflare).

## Diseño
- Cada página es un solo archivo HTML con su CSS y JS dentro. Sin frameworks ni build; no meter librerías nuevas sin preguntar (hoy solo jsPDF desde cdnjs en el panel).
- Marca: ocre `#C0932E`, nogal `#2A2118`; botones con esquinas de 2 px; Fraunces (títulos), Work Sans (cuerpo), IBM Plex Mono (números).

## Su carpeta en la base y sus funciones
- Base `autonomialab-db` (`dorunbacwnkwdatfscri`). **Gremio `suelos`: carpeta `suelos`, sufijo `_suelos`** (aprobado por Carlos el 28 nov; antes `giralda`, renombrado con `datos/cambios/2026-11-28-carpeta-suelos.sql`). Suelos La Giralda es su primer cliente: en `comun.negocios`, slug `suelos-la-giralda`, `tipo = 'suelos'`; producto contratado `suelos`. Nada en el código es propio de este cliente: las webs mandan su slug (`NEGOCIO_SLUG` en el panel, `p_slug` en los formularios).
- Tablas, todas cerradas (RLS sin políticas y sin permisos para la web) y con `negocio_id`: `leads_`, `clientes_`, `proyectos_`, `abonos_`, `gastos_`, `fotos_obra_`, `pendientes_`, `pdf_historial_`, `lead_pdf_historial_`, `proyecto_historial_`, `materiales_obra_`, `ajustes_`, `roles_`, `miembros_`, `notas_cliente_` y `subidas_publicas_suelos`.
- Lo de cada obra (cobros, gastos, fotos, pendientes, PDFs, historial y material) va enlazado por **número de proyecto** (`proyecto_id`) y guarda **quién lo hizo** (`autor_id`, `autor_nombre`), que lo pone la base sola (disparador `obra_antes`). La columna de texto `proyecto` se mantiene y la base la cambia sola si cambia el nombre del proyecto (`proyecto_despues`). Quien no tiene «ver todos los proyectos» solo ve y escribe lo de sus obras asignadas. Notas del historial con `etiqueta` (novedad, comentario, material, problema, visita, cliente_pide). Proyecto con `direccion`, `fecha_inicio`, `fecha_fin`, `proximo_paso` y `proximo_paso_fecha`.
- Funciones que llama la web (en `public`; cada una comprueba sesión, negocio y permiso del rol):
  - Panel (con sesión): `yo_suelos`, `listar_suelos`, `crear_suelos`, `actualizar_suelos`, `borrar_suelos`, `equipo_suelos`, `cambiar_rol_suelos`.
  - Web (sin sesión): `registrar_suelos` (alta en `comun.usuarios`, queda sin rol), `crear_lead_suelos`, `simulacion_suelos`.
  - Solo la base o las Edge Functions: `archivo_permiso_suelos`, `es_dueno_suelos`, `marca_correo_suelos`. Ayudantes en `privado.*_suelos`.
- En `panel.html`, `dbFetch()` traduce las consultas de siempre (`/rest/v1/tabla?col=eq.valor`) a esas funciones; `subirArchivo()` sube PDFs y fotos.
- Archivos: almacén `suelos` (público para leer). Solo se sube por la Edge Function `archivos-suelos`. Quedan sin uso el almacén `giralda` (vacío) y las Edge Functions `archivos-giralda` y `simulacion-giralda` (Gemini automático).
- Datos del negocio (nombre, NIF, teléfono, web): se leen de `comun.negocios`, no se copian; en Ajustes salen sin poder editarse (se cambian desde el panel de plataforma). Código en `supabase/functions/`.
- Cuentas: login de Supabase sobre `comun.usuarios`; el equipo y su rol en `suelos.miembros_suelos`. Cuenta de dueño de Carlos: `backupwxht@gmail.com` (su Gmail normal ya es de La Torre Bar). No eliminar ni cambiar el login.
- Clientes: se identifican por teléfono normalizado (solo dígitos y sin el prefijo 34). La base enlaza sola cada lead y cada proyecto con su cliente (disparador `enlazar_cliente`).
- Cambios en la base: archivo en `datos/cambios/AAAA-MM-DD-nombre.sql`, explicado a Carlos como **PASO OBLIGATORIO** y aplicado solo con su OK. Nada de DELETE ni DROP desde la sesión: eso lo pega Carlos en Supabase → SQL Editor → Run.
- La base antigua (proyecto «Suelos la Giralda», `abrumjkwcwsftdgcruvr`) queda parada como respaldo. No borrarla sin preguntar.

## Dónde se publica
- GitHub Pages desde `main` de `Carloswxht/Sueloslagiralda-web`, dominio propio **`sueloslagiralda.es`** (archivo `CNAME`; `.nojekyll`). DNS en DonDominio: 4 registros A a GitHub (`185.199.108–111.153`) y `www` CNAME a `carloswxht.github.io`; correo de DonDominio (MX y demás) sin tocar.
- **Nunca subir a `main` sin el «fusiónalo» de Carlos:** rama aparte y PR.

## Cómo se prueba (obligatorio antes de cada entrega)
1. Sintaxis de todo el JS de cada archivo tocado.
2. Cada id usado en el JS (`getElementById`, `querySelector('#…')`) existe en el HTML o en una plantilla del propio JS.
3. Etiquetas HTML balanceadas.
4. En Chromium a 390 px con la base simulada (el panel entra, calcula, crea proyecto y recorre todas las pantallas sin errores) y las mismas llamadas contra la base real dentro de una transacción que se deshace (`begin … rollback`). Bloquear el service worker en las pruebas.
5. Decirle a Carlos que se hizo y con qué resultado.

## Hecho
- Migración a `autonomialab-db` (28 nov 2026): carpeta, tablas, funciones seguras y Edge Function `archivos-giralda`; web y panel adaptados; precios por defecto de mercado en Ajustes; seguridad probada (sin sesión, sin rol, instalador con pocos permisos, inyección).
- Simulador manual con Gemini (28 nov).
- Tarea A, presupuestador ↔ leads (28 nov, PR #3, fusionado el 29 nov): al crear o guardar un proyecto, el presupuesto queda en un lead (el de origen si se abrió desde un lead; si no, el último lead abierto de ese teléfono; si no, uno nuevo «Presupuestador»), en «Presupuesto enviado» con su fecha y con su PDF en `lead_pdf_historial`; lead y proyecto, mismo cliente. Los leads «Presupuestador» también pasan a «Reenviar presupuesto» a los 3 días.
- Apartado **Clientes** (29 nov, Fase 1, PR #4, panel v2.1): lista con buscador (nombre o teléfono) y ficha por cliente con WhatsApp, llamar, nuevo presupuesto, cifras (leads, obras y, con permiso de finanzas, facturado, cobrado, pendiente de cobro y gastos), línea de tiempo (leads, PDFs, simulación enviada, cobros e historial de cada obra), leads, PDFs, proyectos y simulaciones. Solo lectura, sin cambios en la base. Lo ven quienes gestionan leads o presupuestos. Versión del panel visible al final del menú (`VERSION_PANEL`).
- **Ficha de proyecto (panel v2.3, 29 nov; base aplicada y PR #5 fusionado el 30 nov):** datos de la obra (cliente con enlace a su ficha, teléfono, dirección editable, 📞 Llamar, 📍 Cómo llegar en Google Maps, fechas de obra), próximo paso con fecha (✓ Hecho lo apunta en el historial), material de la obra (falta → pedido → en obra), nota interna con etiqueta, historial con quién hizo cada cosa, pendientes incluidos y filtros (Todo, Notas, Problemas, Material, Pendientes, Fotos, Dinero). Inicio muestra «Próximos pasos» (atrasados en rojo) y «Obras de esta semana». La ficha del cliente lee el historial por número de proyecto y enseña quién lo hizo. Base: `datos/cambios/2026-11-29-ficha-proyecto.sql` (probado en un Postgres local con dueño e instalador; aplicado en la base real el 30 nov y comprobado: columnas, 9 disparadores, material cerrado a la web, el proyecto existente con su dirección e historial enlazado por número, lectura como Carlos correcta).
- **Panel v2.4 (30 nov):** el correo de entrar, recuperar contraseña y crear cuenta se limpia antes de mandarlo (sin espacios, sin punto ni coma al final y en minúsculas; `limpiarCorreo`/`leerCorreo`). La base ya lo limpiaba al registrar (`privado.limpiar_correo`).
- **Clientes, fase 2 (panel v2.5, 30 nov; base aplicada y PR #7 fusionado el 30 nov):** en la ficha del cliente, aunque no tenga obra: comentarios con etiqueta (Llamada, WhatsApp, Visita / Medición, Presupuesto, Precio, Material, Fecha de obra, Cobro, Incidencia, Reseña) y próximo paso con fecha (✓ Hecho). Todo sale en su línea de tiempo con quién lo hizo; el próximo paso sale también en su tarjeta de la lista y en «Próximos pasos» de Inicio junto a los de las obras. No se editan ni se borran. Lo escriben quienes gestionan leads o presupuestos; quien solo envía mensajes lo lee. Base: `datos/cambios/2026-11-30-notas-cliente.sql` (tabla `notas_cliente_suelos` con autor puesto por la base y `proximo_paso`/`proximo_paso_fecha` en `clientes_suelos`; probado en un Postgres local con dueño, ventas, solo mensajes, instalador y sin sesión; aplicado en la base real y comprobado: tabla cerrada a la web, disparador puesto, lectura como Carlos correcta). Arreglo de paso: Inicio ya no oculta los próximos pasos cuando no hay nada más.
- **Google y compartir (30 nov, panel v2.6):** `robots.txt` y `sitemap.xml` (portada y simulador); en `index.html` y `simulador.html`, descripción, enlace canónico y etiquetas Open Graph con la imagen `compartir.jpg` (1200×630: el icono de la Giralda dorada sobre madera oscura con «Suelos La Giralda · Tarima y suelos · Sevilla», elegido por Carlos) para que se vean bien en WhatsApp; el mismo icono (`icons/`) como icono de pestaña y de acceso directo en la portada y el simulador; los iconos (`icons/`) y la imagen se rehicieron con la Giralda redibujada en alta resolución (los originales, en `archivo/iconos-antiguos/`); en la portada, ficha de negocio para Google (JSON-LD `HomeAndConstructionBusiness`: nombre, web, teléfono y zona Sevilla; sin dirección). El panel lleva `noindex`. Search Console (30 nov): propiedad «Prefijo de la URL» `https://sueloslagiralda.es`, verificada con la etiqueta `google-site-verification` de la portada (no quitarla). `sitemap.xml` enviado el 30 nov (PR #9 fusionado). Falta la ficha de Google Business.
- GitHub Pages con `sueloslagiralda.es`: DNS en DonDominio (fuera de Cloudflare), registro comodín `*` borrado (impedía el certificado), HTTPS emitido y «Enforce HTTPS» marcado (29 nov). Redirect URL `https://sueloslagiralda.es/**` añadida en Supabase (29 nov).
- Bases comunes (PR #1) y gremio `suelos` (PR #2, 28 nov): `comun` y carpeta aplicados en la base, Edge Function `archivos-suelos` desplegada, web con `*_suelos`; comprobado en la base real (alta, lead, slug equivocado rechazado, Ajustes desde `comun`, cliente enlazado, funciones viejas sin permiso).

## Pendiente
- La cuenta que Carlos creó por error en la base antigua (`backupwxht@gmail.com`) se queda allí; no borrar sin su permiso.
- Seguridad: hechos el 30 nov la 2FA de GitHub (Authenticator, códigos de recuperación descargados; falta apuntarlos en papel) y el cambio de contraseña de DonDominio. También el 30 nov: Authenticator (TOTP) en DonDominio y «Bloqueo de modificaciones» del dominio activado. La renovación del dominio sigue en **Manual** (Carlos no quiso la automática): tarea programada que le avisa el 30 ago 2027 para revisarla.
- Tarea C (limpieza). (La B, Open Graph, hecha el 30 nov.)
- Enlace de reseña de Google (`[ENLACE PENDIENTE]`; Carlos aún no tiene ficha de Google Business, 30 nov) e iframe de avisos con URL de ejemplo (`tu-dominio-ia-partner`).
- **Revisión de la web para clientes (30 nov):** retiradas las reseñas inventadas y el «antes y después» sin fotos, y las promesas de plazo («en un día», «en horas», «esa misma tarde»; Carlos: ni una habitación se garantiza en un día; el plazo se da en la visita). Falta antes de enseñarla: aviso legal, política de privacidad y casilla de «acepto» en los formularios de la portada (necesita nombre y NIF del titular), y que Carlos confirme: garantía de 10 años, seguro de responsabilidad civil y la zona (Sevilla y área metropolitana o provincia). Carlos **aún no está dado de alta como autónomo** (30 nov): se quitó de la web «Autónomo dado de alta · Seguro de responsabilidad civil» (pie de las tres páginas) y la tarjeta «Alta legal y seguro» (ahora «Visita y presupuesto sin compromiso»); volver a ponerlo cuando lo esté. El correo info@sueloslagiralda.es existe. Carlos es el instalador y trabaja con ayudantes («su propio equipo»: los ayudantes son trabajadores suyos, confirmado el 30 nov): «Quiénes somos» y «Trato directo: equipo propio, no subcontratado, con Carlos al frente» lo cuentan así. Puede usar fotos de obras que instaló él trabajando para otras empresas, presentadas como «Trabajos de Carlos, antes de fundar Suelos La Giralda», sin caras, direcciones ni marcas de esas empresas. Pendiente también: reseñas reales (ficha de Google Business) y esas fotos.
- Copias de seguridad y plan Pro: según las bases (Fase 5).

## Revisión contra las bases (28 nov; corregida y aplicada)
- Bien: carpeta propia cerrada; nada suelto en `public` salvo funciones; sufijo en todo; la web solo llama a funciones; login de Supabase sobre `comun.usuarios`; `es_dueno_` y `marca_correo_` creadas; sin claves secretas en el repositorio ni en el historial.
- Corregido y aplicado con el PR #2 (carpeta `suelos`): nombre del gremio, sin lectura de `autonomialab`, datos del negocio leídos de `comun`, sin slug ni nombre fijos en la base. Funciones viejas `*_giralda` sin permiso (borrarlas lo pega Carlos si quiere).
- El cambio de `tipo` en `comun.negocios` y el producto `suelos` (`datos/cambios/2026-11-28-comun-tipo-suelos.sql`) se aplicó desde aquí, solo para el negocio propio, como hacen Gymbro y MultiBar.

## Para llevar a las bases (desde `autonomialab`)
- Añadir al registro de productos el gremio **Suelos** (carpeta `suelos`, sufijo `_suelos`, repositorio `Carloswxht/Sueloslagiralda-web`, web `sueloslagiralda.es` con dominio propio en vez de subdominio de `autonomialab.es`; primer cliente: Suelos La Giralda).
- Anotar que `comun.negocios.tipo` de Suelos La Giralda y su producto contratado pasaron a `suelos` (28 nov, desde esta sesión).
- Quitar «Suelos la Giralda» de la lista de «No tocar» (su base antigua queda parada como respaldo).
- Anotar que `https://sueloslagiralda.es/**` ya está en las Redirect URLs de Supabase (lo añadió Carlos el 29 nov).

## Dónde lo dejamos (30 nov 2026)
- Web y panel funcionando en `https://sueloslagiralda.es` (con candado). Pendiente: probar «¿Olvidaste tu contraseña?» de punta a punta y desconectar del todo el proyecto antiguo de Cloudflare Pages.
- Carlos es dueño del panel nuevo (`backupwxht@gmail.com`, usuario 34) y ya lo usa.
- PR #1 (bases), #2 (gremio `suelos`), #3 (presupuestador ↔ leads) y #4 (Clientes, panel v2.1) fusionados.
- **PR #5 fusionado (30 nov):** contraseña de 8 (v2.2) + ficha de proyecto (v2.3), con su base aplicada antes. **PR #6 fusionado (30 nov):** correo dictado limpio (v2.4). **PR #7 fusionado (30 nov):** Clientes fase 2 (v2.5), con su base aplicada antes. **PR #8 fusionado (30 nov):** web lista para Google y WhatsApp, iconos nítidos (v2.6).
- **Google:** Search Console verificado y `sitemap.xml` enviado (30 nov); Google tardará días o semanas en enseñar la web. Falta crear la ficha de Google Business (también hace falta para el enlace de reseñas).
- **Próximos trabajos pedidos por Carlos (29 nov), después de arreglar HTTPS:**
  1. **Apartado «Clientes»** (Fase 1 hecha el 29 nov; Fase 2, comentarios y próximo paso del cliente, publicada el 30 nov con la v2.5): una ficha por cliente (identificado por su móvil) con todo su historial: proyectos hechos, presupuestos pedidos (leads y PDFs), simulaciones, cobros y comentarios con etiqueta estilo contact center («comments» de Claro: Llamada, WhatsApp, Visita/Medición, Presupuesto, Precio, Material, Fecha de obra, Cobro, Incidencia, Reseña) y «próximo paso» con fecha en Inicio.
  2. **Apartado de obra («Pendientes / Novedades»)** (hecho en buena parte con la ficha de proyecto v2.3; ideas aparcadas: fotos por fase antes/durante/después, datos de acceso a la vivienda, firma de conformidad): todo lo que pasa en cada obra centralizado: novedades, fotos, lo que se necesita (material), problemas surgidos y pendientes; visible para todo el equipo o según el rol de cada uno.
  - Base de partida: historial del proyecto (`proyecto_historial_suelos`, automático), pendientes con etiqueta (`pendientes_suelos`), fotos (`fotos_obra_suelos`) e historial del cliente por móvil (botón 🕐). Necesitará tablas nuevas en la carpeta `suelos`.
- **HTTPS (29 nov):** el certificado no salía. Causa encontrada: el registro comodín `*.sueloslagiralda.es` (CNAME a `hostingsrv133.dondominio.com`) en DonDominio, que GitHub desaconseja; hace que `_acme-challenge` apunte al alojamiento de DonDominio. Pasos dados a Carlos: borrar solo ese registro (el correo tiene sus registros propios) y luego quitar y volver a poner el dominio en GitHub Pages.
