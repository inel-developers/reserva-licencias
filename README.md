# Reserva de USBs

Sistema interno para reservar por horas los USBs del laboratorio. Cada USB
contiene un software distinto:

- **DigSILENT PowerFactory**
- **PSCAD**
- **ETAP**

La página pública permite reservar sin crear cuenta; solo se piden nombres,
apellidos, área y un motivo opcional. El panel administrativo está protegido con
Supabase Auth y permite editar, cancelar, auditar y exportar las reservas.

## Stack

- **Svelte 5** (runes: `$state`, `$derived`, `$props`, `$effect`)
- **Vite 8** + **TypeScript**
- **Supabase** (Postgres, RLS, RPC `security definer`, Auth)
- **jsPDF** + **jspdf-autotable** para comprobantes y resúmenes PDF
- **qrcode** para el QR de consulta
- Zona horaria de referencia: **America/Lima (GMT-5)**

## Funcionalidades

### Página pública (`#/`)

- Calendario mensual con indicadores de ocupación por software.
- Matriz de reservas en bloques de **30 minutos**, de **00:00 a 24:00**.
  - Escritorio: tiempo en el eje vertical, softwares en columnas.
  - Móvil: softwares en filas, tiempo en el eje horizontal.
- Selección por arrastre en escritorio y por toques (inicio → fin) en móvil.
- Celdas libres en azul pastel, ocupadas en rojo pastel, seleccionadas en azul
  fuerte y horarios pasados en gris.
- Las celdas ocupadas solo muestran **área y rango de tiempo**.
- Reservas desde el mismo día (solo bloques futuros) hasta **30 días** de
  anticipación.
- Una reserva por operación; una persona puede reservar varios softwares a la
  misma hora.
- Al confirmar se muestra un aviso **IMPORTANTE**, el código de reserva, un QR y
  la opción de descargar un PDF con todos los datos.

### Consulta (`#/consulta`)

- Búsqueda por código de reserva.
- Visualización del estado, datos y comprobante PDF.
- Cancelación por código (con motivo opcional) mientras la reserva no haya
  terminado.

### Administración (`#/admin`)

- Login con correo y contraseña de Supabase Auth.
- Solo las cuentas registradas en `public.admins` pueden entrar.
- Panel de resumen: reservas de hoy, ocupación, próximos 7 días, canceladas,
  horas activas, quién tiene cada USB ahora mismo y horas por área.
- Tabla de reservas con filtros por rango de fechas, área, software, estado y
  texto libre.
- Edición y cancelación de reservas activas.
- Auditoría de creación, edición y cancelación con diferencias antes/después.
- Exportación a PDF y CSV del listado filtrado, más PDF individual por reserva.

## Requisitos

- Node.js 20 o superior
- Un proyecto de Supabase
- npm

## Puesta en marcha

### 1. Instalar dependencias

```bash
npm install
```

### 2. Crear el proyecto en Supabase

1. Entra a <https://supabase.com/dashboard> y crea un proyecto nuevo.
2. Espera a que termine la provisión de la base de datos.
3. Abre **SQL Editor**.

### 3. Ejecutar el esquema

Copia **todo** el contenido de [`supabase/schema.sql`](supabase/schema.sql) en el
SQL Editor y ejecútalo. El script es idempotente en su mayoría y crea:

- Tablas `areas`, `usbs`, `reservas`, `auditoria` y `admins`.
- Restricción de exclusión que impide solapamientos activos por USB y día.
- Funciones RPC públicas: `crear_reserva`, `consultar_reserva`,
  `cancelar_reserva`, `disponibilidad_dia`, `disponibilidad_mes`.
- Funciones RPC de administración: `admin_actualizar_reserva`,
  `admin_cancelar_reserva`, `es_admin`, `generar_codigo`.
- Políticas RLS y permisos.
- Datos iniciales: las 9 áreas (AGC, AEI, AMG, AEC, AES, OTI, ADM, OEO, ATC) y
  los 3 USBs.

### 4. Configurar las variables de entorno

En **Project Settings → API** copia:

- `Project URL`
- `anon public` key

Crea un archivo `.env` en la raíz del proyecto (puedes copiar `.env.example`):

```env
SUPABASE_URL=https://tu-proyecto.supabase.co
SUPABASE_ANON_KEY=tu-anon-key-publica
```

Opcionalmente puedes definir el contacto de soporte que verán los usuarios:

```env
SUPPORT_EMAIL=soporte@tu-dominio.com
```

> Usa únicamente la **anon key**. Nunca pongas la `service_role` key en el
> frontend.

El archivo `.env` está incluido en `.gitignore`, así que **no se sube a GitHub**.
Solo se versiona `.env.example` como plantilla.

Si faltan estas variables o el servidor no responde, la aplicación muestra la
pantalla **“Servidor no conectado”** (con cinta de advertencia) e invita a
contactar a soporte. Los detalles técnicos solo aparecen en la consola del
navegador en desarrollo.

En la esquina superior derecha de todas las pantallas hay un indicador del
estado de Supabase:

- **Punto verde parpadeante** → servidor activo.
- **💀 en rojo** → sin conexión.
- **Amarillo** → comprobando.

El indicador consulta la base de datos cada 30 segundos, al volver a la pestaña
y al recuperar la conexión. También puedes hacer clic en él para reintentar de
inmediato.

### 5. Crear el usuario administrador

1. En Supabase, ve a **Authentication → Users** y pulsa **Add user**.
2. Ingresa un correo y una contraseña.
3. Marca la opción **Auto Confirm User** (o confirma el correo manualmente).
4. Vuelve al **SQL Editor** y registra el usuario como administrador,
   cambiando el correo:

```sql
insert into public.admins (user_id, email)
select id, email
from auth.users
where email = 'admin@tu-dominio.com'
on conflict (user_id) do nothing;
```

Recomendación: en **Authentication → Providers → Email**, desactiva
**Enable sign ups** para que nadie pueda crear cuentas por su cuenta. El único
acceso será el usuario administrador que crees manualmente.

### 6. Ejecutar en desarrollo

```bash
npm run dev
```

Abre la URL que muestra Vite (normalmente `http://localhost:5173`).

## Rutas

La aplicación usa enrutamiento por hash, así que funciona en cualquier hosting
estático sin configurar rewrites:

- `#/` → reserva pública
- `#/consulta` → consulta y cancelación por código
- `#/admin` → panel administrativo

## Scripts

```bash
npm run dev      # servidor de desarrollo
npm run check    # svelte-check + TypeScript
npm run build    # build de producción en dist/
npm run preview  # sirve el build localmente
```

## Build y despliegue

```bash
npm run build
```

El resultado queda en `dist/`. Puedes desplegarlo en Vercel, Netlify, Cloudflare
Pages o cualquier hosting estático.

- Configura las variables `SUPABASE_URL` y `SUPABASE_ANON_KEY` en el
  panel del hosting.
- Al ser una SPA con hash routing, no necesitas reglas de rewrite para las
  rutas.

### GitHub Pages

El repositorio incluye el flujo
[`.github/workflows/deploy.yml`](.github/workflows/deploy.yml), que compila y
publica automáticamente en GitHub Pages en cada push a `main` (o `master`).

1. Sube el proyecto a un repositorio de GitHub (el `.env` **no** se sube).
2. Entra a **Settings → Secrets and variables → Actions**. Puedes crearlos en
   la pestaña **Secrets** (recomendado) o en **Variables**; el flujo acepta
   ambas. Crea:

   | Nombre | Valor |
   |---|---|
   | `SUPABASE_URL` | Project URL de Supabase |
   | `SUPABASE_ANON_KEY` | anon / publishable key |
   | `SUPPORT_EMAIL` | Opcional: correo de soporte |

   Asegúrate de crearlos a nivel de **repositorio**, no dentro de un
   *environment* (los secretos de environment no llegan al job de build).

3. Entra a **Settings → Pages** y en **Source** elige **GitHub Actions**.
4. Haz push a `main` o ejecuta el flujo manualmente desde la pestaña
   **Actions**. La URL quedará como
   `https://usuario.github.io/repositorio/`.

> Vite incrusta las variables en el build. Por eso deben existir como secretos
> o variables del repositorio: sin ellas, la página publicada mostrará la
> pantalla de servidor no conectado.
>
> El flujo incluye el paso **“Verificar variables de Supabase”**: en el log verás
> `SUPABASE_URL: OK` o `SUPABASE_URL: FALTA`. Si dice FALTA, revisa el nombre y
> que estén a nivel de repositorio. Los valores nunca se imprimen.
>
> Recuerda que el runner usa el `deploy.yml` que está **subido a GitHub**; si
> editaste el flujo en local, primero haz commit y push.

El proyecto usa `base: './'` en `vite.config.ts`, de modo que los recursos
funcionan tanto en la raíz del dominio como en un subdirectorio
`/repositorio/`.

## Reglas de negocio

- El día se divide en bloques de 30 minutos; el fin es exclusivo. Por ejemplo,
  de 08:00 a 09:30 ocupa tres bloques: 08:00, 08:30 y 09:00.
- Una reserva no puede cruzar la medianoche.
- No hay duración máxima distinta del día completo.
- Para el mismo día solo se permiten bloques cuya hora de inicio sea futura.
- La reserva máxima es a 30 días desde hoy (hora de Perú).
- El código de reserva tiene 8 caracteres aleatorios de un alfabeto sin
  ambigüedades. Se muestra como `ABCD-1234`.
- La base de datos garantiza que dos reservas activas del mismo USB no se
  solapen, incluso ante solicitudes simultáneas.
- Las reservas terminadas no se pueden cancelar.

## Seguridad

- El público **no** tiene acceso directo de lectura/escritura a `reservas` ni a
  `auditoria`; todo pasa por funciones RPC `security definer`.
- Las funciones públicas validan datos, fechas, horarios y disponibilidad.
- Las funciones administrativas verifican `es_admin()` antes de modificar datos.
- RLS permite leer `reservas` y `auditoria` solo a usuarios autenticados que
  estén en `public.admins`.
- La restricción `reservas_sin_solape` es la última barrera contra
  solapamientos.
- La identidad del administrador queda registrada en la auditoría mediante
  `auth.uid()` y `auth.jwt() ->> 'email'`.

## Estructura del proyecto

```text
supabase/
  schema.sql                 Esquema completo para Supabase
src/
  App.svelte                 Enrutamiento por hash, cabecera y pie
  app.css                    Sistema de diseño global
  main.ts                    Punto de entrada
  lib/
    supabase.ts              Cliente de Supabase y validación de variables
    connection.svelte.ts     Monitor del estado de Supabase
    support.ts               Mensajes de error y contacto de soporte
    types.ts                 Tipos compartidos
    toast.svelte.ts          Notificaciones
    utils/
      date.ts                Fechas, bloques y zona horaria de Perú
      export.ts              PDF y CSV
    components/
      PublicPage.svelte      Página pública
      Calendario.svelte      Calendario mensual
      Matriz.svelte          Matriz de reservas
      ModalReserva.svelte    Formulario de reserva
      Confirmacion.svelte    Código, aviso IMPORTANTE, QR y PDF
      ConsultaPage.svelte    Consulta y cancelación por código
      ServerNotice.svelte    Pantalla de servidor no conectado
      StatusIndicator.svelte Indicador de estado de Supabase
      Icon.svelte            Iconos SVG
      Modal.svelte           Modal accesible
      Toast.svelte           Notificaciones
      admin/
        AdminPage.svelte     Orquestador del panel
        AdminLogin.svelte    Login con Supabase Auth
        AdminResumen.svelte  KPIs y estado actual
        AdminTabla.svelte    Listado y acciones
        AdminEditar.svelte   Edición de reservas
        AdminCancelar.svelte Cancelación de reservas
        AdminAuditoria.svelte Historial de cambios
```

## Solución de problemas

**La app muestra “Servidor no conectado”.**
Puede ser que falte el archivo `.env`, que el proyecto de Supabase esté pausado,
que las variables de GitHub Actions no estén configuradas o que no haya
conexión. Verifica las variables, reinicia `npm run dev` y revisa la consola del
navegador en desarrollo para ver el detalle técnico. El indicador de la esquina
superior derecha permite reintentar con un clic.

**GitHub Pages muestra la pantalla de servidor no conectado.**
Las variables se incrustan al compilar. Revisa que los secretos
`SUPABASE_URL` y `SUPABASE_ANON_KEY` existan en
**Settings → Secrets and variables → Actions**, y vuelve a ejecutar el flujo de
despliegue.

**El flujo falla con `Get Pages site failed` / `Not Found`.**
Significa que GitHub Pages todavía no está activado en el repositorio. Entra a
**Settings → Pages** y en **Build and deployment → Source** elige
**GitHub Actions**. Después vuelve a ejecutar el flujo desde la pestaña
**Actions → Deploy a GitHub Pages → Re-run all jobs**. No hace falta ningún
token adicional: el flujo usa `GITHUB_TOKEN`, y `configure-pages` solo puede
detectar el sitio cuando Pages ya está habilitado una vez.

**El login dice “Esta cuenta no tiene permisos de administrador”.**
El usuario existe en Auth pero no está en `public.admins`. Ejecuta el `insert`
del paso 5 con el correo correcto y vuelve a iniciar sesión.

**No aparecen reservas en el panel.**
Revisa que el rango de fechas incluya las reservas y que hayas ejecutado el
esquema completo, incluidos los `grant` y las políticas RLS.

**No se puede reservar un bloque.**
La matriz se actualiza automáticamente. Si el bloque acaba de ocuparse, la base
de datos rechazará la operación y se refrescará la disponibilidad. Elige otro
bloque.

**El PDF no se descarga.**
Algunos navegadores bloquean descargas automáticas. Permite las descargas del
sitio e inténtalo de nuevo.

**La hora no coincide.**
Toda la lógica de reservas usa `America/Lima`. Compara con la hora del servidor
de Perú; el navegador puede estar en otra zona horaria.
