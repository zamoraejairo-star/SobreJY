# Boda Jairo Camilo & Yuneisy · Invitaciones y gestión de invitados

Aplicación web real: base de datos PostgreSQL compartida (Supabase), autenticación de administradores, enlaces privados por invitado y validación de confirmaciones en el servidor. El sitio se publica gratis en GitHub Pages.

## Archivos

| Archivo | Para qué sirve |
|---|---|
| `index.html` | Invitación digital personalizada (se abre con `?i=<token>`) |
| `admin.html` | Panel privado de los novios |
| `galeria.html` | Galería colaborativa (enlace o QR) |
| `config.js` | URL y clave pública de Supabase |
| `common.js` | Funciones compartidas |
| `supabase/schema.sql` | Tablas, reglas de seguridad y funciones del servidor |

## Instalación (unos 20 minutos)

### 1. Base de datos en Supabase
1. Crea una cuenta en **supabase.com** → *New project*. Elige la región **South America (São Paulo)** y guarda la contraseña de la base de datos.
2. Ve a **SQL Editor → New query**, pega todo el contenido de `supabase/schema.sql` y pulsa **Run**. Debe terminar en *Success*.
3. **Authentication → Sign In / Providers → Email**: desactiva **Allow new users to sign up**. Así nadie más puede crear cuentas.
4. **Authentication → Users → Add user → Create new user**: crea un usuario para Jairo y otro para Yuneisy (correo y contraseña, marca *Auto Confirm User*).
5. Vuelve al **SQL Editor** y ejecuta, con sus correos reales:
   ```sql
   insert into public.administradores (user_id, email)
   select id, email from auth.users where email in ('correo-jairo@ejemplo.com', 'correo-yuneisy@ejemplo.com')
   on conflict do nothing;
   ```
6. **Project Settings → API**: copia la **Project URL** y la clave **anon public** (o *Publishable key*) y pégalas en `config.js`.

### 2. Publicar el sitio en GitHub Pages
1. En GitHub crea un repositorio nuevo, por ejemplo `boda`. Puede ser público: no contiene datos de invitados, que viven solo en Supabase.
2. Sube todos los archivos manteniendo la carpeta `supabase/`.
3. **Settings → Pages → Build and deployment → Deploy from a branch → main / (root)**.
4. Tu sitio quedará en `https://zamoraejairo-star.github.io/BodaJZYL/`. Escribe esa dirección en `URL_PUBLICA` de `config.js`.
5. En Supabase, **Authentication → URL Configuration → Site URL**: pon la dirección del panel (`https://zamoraejairo-star.github.io/BodaJZYL/admin.html`) para que funcione la recuperación de contraseña.

### 3. Empezar
1. Abre `https://zamoraejairo-star.github.io/BodaJZYL/admin.html` e ingresa.
2. **Evento**: completa el lugar, el código de vestimenta, el aforo, la fecha límite y las fotos.
3. **Invitados**: crea invitaciones o descarga la plantilla, llénala en Excel e impórtala.
4. **Envíos**: pulsa *Enviar por WhatsApp* en cada invitado. El mensaje sale listo con su enlace personal.

## Cómo funciona

- **Una invitación = una persona o familia.** El campo *Acompañantes autorizados* define los cupos: titular + acompañantes.
- **Enlaces seguros y permanentes**: cada invitación tiene un identificador aleatorio de 122 bits. Editar los datos del matrimonio o del invitado **no cambia el enlace**. Solo cambia si usas *Generar enlace nuevo*, por ejemplo si un enlace llegó a quien no debía.
- **Confirmación sin registro**: el invitado responde desde su enlace. El servidor valida que no supere sus cupos, que no se supere el aforo total del evento y que no haya vencido la fecha límite. Puede cambiar su respuesta hasta esa fecha.
- **Seguimiento**: se registran el número de aperturas, la primera y la última apertura, la fecha de respuesta, el envío y los recordatorios. *Ver* desde el panel abre la invitación en modo vista previa, sin contar aperturas.
- **Recordatorios**: la pestaña *Envíos → Recordatorios* lista las invitaciones enviadas que siguen pendientes, con su propio mensaje.
- **Mesas**: crea mesas, asigna invitaciones (el servidor no permite exceder la capacidad), imprime la lista de asistentes o la distribución por mesa, o expórtalas a Excel. Las invitaciones pendientes reservan todos sus cupos hasta que respondan.
- **Galería**: comparte el QR o el enlace. Los invitados suben fotos sin registrarse y las imágenes se optimizan en el celular antes de subir. Desde el panel puedes ocultar o borrar fotos, cerrar la galería o cambiar el código.

## Seguridad y datos personales

- Los invitados **no pueden leer ninguna tabla**. Solo acceden a su propia invitación mediante funciones del servidor, que nunca devuelven teléfonos ni datos de otros invitados.
- Solo los usuarios registrados en `administradores` pueden ver o modificar datos. Las reglas RLS de PostgreSQL lo exigen aunque alguien manipule la página.
- La clave `anon` de `config.js` es pública por diseño. Nunca pongas la clave `service_role` en el sitio.
- Las páginas tienen `noindex` para que los buscadores no las indexen.

## Recomendaciones

- El plan gratuito de Supabase **pausa el proyecto tras 7 días sin actividad**. Entra al panel al menos una vez por semana hasta la boda (con invitados abriendo enlaces no ocurre).
- Exporta el Excel de invitados de vez en cuando como respaldo.
- Para actualizar el esquema más adelante, vuelve a ejecutar `schema.sql`: no borra datos.
