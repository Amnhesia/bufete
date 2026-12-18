# Bufete

Aplicación web para despachos de abogados: expedientes, agenda procesal con cómputo de plazos, escritos a partir de plantillas y avisos por correo a abogados y clientes.

Hecha con Flutter (web) y Supabase (Postgres, autenticación y funciones).

![Inicio](docs/capturas/inicio.png)

## Qué hace

- **Expedientes.** Referencia interna, autos, órgano, contraparte, responsable, honorarios y estado. Cada expediente tiene su historial de actuaciones, sus plazos, sus escritos y el tiempo dedicado.
- **Agenda y plazos.** Vista mensual y del día, con vencimientos, vistas, reuniones y tareas. Calcula el último día de un plazo en días hábiles desde la notificación: excluye fines de semana, fiestas nacionales (Viernes Santo incluido), agosto, del 24 de diciembre al 6 de enero y los festivos autonómicos o locales que se configuren. Avisa si eliges una fecha inhábil y se puede exportar a Outlook, Google Calendar o Apple (`.ics`).
- **Escritos desde plantillas.** Las plantillas son texto normal con marcadores `{{dato}}`. Al redactar, cada marcador se convierte en un campo; los datos del expediente (cliente, DNI, juzgado, autos, letrado…) se rellenan solos. La vista previa resalta lo que falta y el resultado se descarga en PDF o se guarda en el expediente.
- **Avisos por correo.** Recordatorio al responsable con la antelación elegida y el mismo día; aviso al cliente cuando se marca el plazo para ello; alerta si un vencimiento se queda sin marcar como hecho; agenda semanal los lunes. También se puede escribir al cliente desde la ficha del expediente. Todo queda en un historial.
- **Usuarios y permisos.** Alta por invitación, con tres roles (administrador, abogado, asistente). Los permisos se aplican en la base de datos con RLS, no solo en la interfaz.
- **Además:** búsqueda global (`Ctrl K`), panel de inicio con lo urgente, registro de horas con exportación a CSV, tema oscuro, registro de auditoría de cambios y diseño adaptado al móvil.

| Expediente | Agenda | Escrito |
|---|---|---|
| ![](docs/capturas/expediente.png) | ![](docs/capturas/agenda.png) | ![](docs/capturas/escrito.png) |

## Probarla sin servidor

Sin configuración arranca en modo demostración, con datos de ejemplo guardados en el navegador y los correos simulados:

```bash
flutter pub get
flutter run -d chrome
```

Cuentas de prueba (contraseña `demo`): `marta@ibanezortega.es` (administradora), `javier@ibanezortega.es` (abogado) y `lucia@ibanezortega.es` (asistente).

## Puesta en marcha con Supabase

1. Crea un proyecto en [supabase.com](https://supabase.com) e instala la [CLI](https://supabase.com/docs/guides/cli).
2. Aplica el esquema y despliega las funciones:

   ```bash
   supabase link --project-ref <ref-del-proyecto>
   supabase db push
   supabase functions deploy notificar
   supabase functions deploy invitar-usuario
   supabase functions deploy recordatorios --no-verify-jwt
   ```

3. Configura el correo. Se usa [Resend](https://resend.com); hace falta un dominio verificado.

   ```bash
   supabase secrets set \
     RESEND_API_KEY=re_... \
     CORREO_REMITENTE="Despacho <avisos@tudominio.es>" \
     NOMBRE_DESPACHO="Nombre del despacho" \
     APP_URL=https://app.tudominio.es \
     CRON_SECRET=<cadena aleatoria larga>
   ```

4. Activa los recordatorios diarios guardando en Vault (editor SQL) la URL del proyecto y el mismo secreto:

   ```sql
   select vault.create_secret('https://<ref>.supabase.co', 'project_url');
   select vault.create_secret('<el mismo CRON_SECRET>', 'cron_secret');
   ```

   La tarea se ejecuta cada día a las 05:30 UTC (ver `supabase/migrations/*_recordatorios.sql`).

5. En *Authentication → Settings* desactiva el registro público y pon la URL de la aplicación como *Site URL*. Crea el primer usuario desde *Authentication → Users*: será el administrador. El resto se invita desde la propia aplicación.

6. Compila la web con las claves del proyecto:

   ```bash
   cp config/ejemplo.json config/produccion.json   # y rellena URL y clave publicable
   flutter build web --release --dart-define-from-file=config/produccion.json
   ```

   El contenido de `build/web` se sirve como sitio estático (Netlify, Cloudflare Pages, Firebase Hosting, Nginx…). Configura el servidor para que todas las rutas devuelvan `index.html`.

## Estructura

```
lib/
  core/        cómputo de plazos, motor de plantillas, formato, .ics, tema
  data/        modelos, repositorio (Supabase y demostración), providers
  features/    una carpeta por sección de la aplicación
  widgets/     componentes comunes
supabase/
  migrations/  esquema, RLS, auditoría, plantillas iniciales y cron
  functions/   notificar, invitar-usuario y recordatorios (Deno)
test/          pruebas del cómputo de plazos y de las plantillas
```

## Notas

- El cómputo de plazos sigue el criterio general de la LEC (arts. 130 y 133). Agosto y el periodo de Navidad se pueden activar o desactivar en *Ajustes*, donde también se añaden los festivos del partido judicial. Comprueba siempre los vencimientos críticos.
- El generador de PDF se carga de forma diferida: no pesa en la primera carga de la aplicación.
- Las tipografías (Public Sans y Source Serif 4, licencia OFL) van incluidas y recortadas al juego de caracteres latino.
