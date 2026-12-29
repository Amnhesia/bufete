# Bufete

Aplicación web para estudios de abogados en el Perú: expedientes con sus documentos, agenda procesal que propone el plazo legal, redacción de escritos y minutas con plantillas (también a partir de los Word del estudio), membretes propios, consulta de DNI y RUC, seguimiento del CEJ, una página de consulta para el cliente y avisos por correo a abogados y clientes.

Hecha con Flutter (web) y Supabase (Postgres, autenticación y funciones).

![Inicio](docs/capturas/inicio.png)

## Qué hace

- **Expedientes.** N° de expediente judicial, juzgado o entidad, especialista legal, proceso, contraparte, responsable, honorarios y estado. Cada expediente tiene su historial de actuaciones, sus plazos, sus documentos, sus escritos y el tiempo dedicado.
- **Documentos del expediente.** Resoluciones, cédulas, escritos presentados y anexos en PDF, Word o imagen (hasta 25 MB, varios a la vez). Se ven sin descargarlos: el PDF y las imágenes en la propia página, el Word como texto. Cada archivo lleva su tipo y la fecha del documento; desde una cédula o resolución se calcula el plazo con la fecha de notificación ya puesta.
- **Agenda y plazos.** Vista mensual y del día, con vencimientos, audiencias, reuniones y tareas. Calcula el último día de un plazo en días hábiles desde el día siguiente a la notificación: excluye sábados, domingos, feriados nacionales (Jueves y Viernes Santo incluidos), el 4 de agosto (Día del Juez, opcional) y los feriados regionales o días no laborables que se añadan. Avisa si eliges una fecha inhábil y exporta a Outlook, Google Calendar o Apple (`.ics`).
- **Plazo legal propuesto.** Al registrar una notificación se elige qué se notificó (traslado de la demanda, sentencia, auto, requerimiento…) y la aplicación propone el plazo que fija la ley según la vía del expediente: Código Procesal Civil (conocimiento, abreviado, sumarísimo, ejecución y recursos), Nueva Ley Procesal del Trabajo 29497, Código Procesal Penal, proceso contencioso administrativo, familia, procesos constitucionales, procedimiento administrativo (TUO de la Ley 27444) y tributario. Cuenta en días hábiles, naturales o meses (art. 183 del Código Civil) y, si la notificación llegó a la casilla SINOE, desde el segundo día hábil siguiente (art. 155-C de la LOPJ). Quien registra confirma o corrige el resultado.
- **Redacción tipo Word.** El escrito se redacta sobre una hoja A4 con cinta de opciones: fuente y tamaño, negrita, cursiva, subrayado, tachado, subíndice y superíndice, color de letra y resaltado, viñetas y numeración, sangría, interlineado, alineación, buscar y reemplazar, deshacer, zoom y contador de palabras. Lleva **regla** en centímetros, horizontal y vertical: los márgenes se arrastran, se eligen de un menú (normal, estrecho, moderado, ancho) o se escriben con su medida exacta, y se guardan con el escrito. Los triángulos de la regla son las sangrías (izquierda, derecha y de primera línea) y solo mueven los párrafos seleccionados. Todo se **deshace y rehace** con Ctrl+Z y Ctrl+Y, por palabras al escribir y de una vez en cada orden, también los márgenes. Valen los **atajos de Word**, en español o en inglés: la lista se abre con F1. Se descarga en **Word (.docx)** o PDF.
- **Plantillas peruanas.** 35 modelos listos: escritos judiciales (apersonamiento, variación de domicilio procesal y casilla SINOE, apelación, medida cautelar, desalojo…), familia, laboral, penal, minutas notariales (compraventa, constitución de S.A.C. y E.I.R.L., donación, anticipo de legítima, poder, mutuo), sucesión intestada notarial, cartas notariales, conciliación extrajudicial, procedimiento administrativo (TUO de la Ley 27444, Ley 27806) y contratos. Los datos del expediente (cliente con sus generales, N° de expediente, juzgado, abogado, colegiatura, casilla…) se rellenan solos y el resto se completa en un formulario agrupado por interviniente. Los importes salen también en letras («MIL DOSCIENTOS CINCUENTA Y 00/100 SOLES»).
- **Catálogo de datos para las plantillas.** Al editar una plantilla, un buscador reúne 170 datos con un ejemplo de cómo quedan escritos. Unos 50 se rellenan solos: cliente (también en mayúsculas), expediente (Corte Superior, distrito judicial, especialidad y año a partir del número del CEJ; contraparte, honorarios en cifras y en letras), próxima audiencia con su hora y lugar, próximo plazo, abogado, estudio, y la fecha con o sin ciudad. Los demás son datos frecuentes, por materia, que se escriben al redactar: escrito, resoluciones, audiencias, importes, familia, laboral, penal, inmuebles, vehículos, notarial, conciliación, contratos y sociedades. Las generales de 27 partes (vendedor, arrendatario, apoderado…), como persona o como empresa, se insertan con un clic, y hay textos listos como la cabecera del escrito o el cierre con firma. Al redactar, cada casilla muestra su ejemplo.
- **Modelos propios desde Word.** Se sube un .docx del estudio y queda como plantilla: conserva negritas, subrayados, alineación y numeración, y convierte en datos lo que ya estaba marcado (`[NOMBRE DEL CLIENTE]`, `«DNI»`, `<<FECHA>>`, `{MONTO}`, `XXXXXXXX`, campos de combinación de correspondencia). Lo que coincide con un dato del expediente (cliente, N° de expediente, juzgado…) se rellena solo. Lo que falte se marca seleccionándolo en el texto y pulsando *Convertir selección en dato*.
- **Membretes y marcas de agua.** Se sube un Word en blanco con el membrete, el pie o la marca de agua ya puestos y queda como modelo. Al redactar se elige qué membrete usar; el Word descargado conserva la cabecera, el pie, la marca de agua y los márgenes del original, y la vista previa y el PDF los reproducen.
- **Consulta de DNI y RUC.** Con la API de RomSystems, al escribir un DNI se rellenan nombres y apellidos; con un RUC, la razón social y el domicilio fiscal (y se avisa si el contribuyente está de baja o no habido). Ocupación, estado civil y domicilio real se escriben a mano. Funciona en la ficha del cliente y en cada DNI o RUC de las plantillas.
- **Avisos por correo.** Recordatorio al responsable con la antelación elegida y el mismo día; aviso al cliente cuando se marca el plazo para ello; alerta si un vencimiento se queda sin marcar como hecho; agenda semanal los lunes. También se puede escribir al cliente desde la ficha del expediente. Todo queda en un historial.
- **Seguimiento del CEJ.** Una sección del menú reúne todos los expedientes judiciales en curso: los que toca revisar en la Consulta de Expedientes Judiciales del Poder Judicial (primero los nunca revisados y los más antiguos), los que están al día con la fecha de su próxima revisión, y los que están ante un juzgado o sala sin un número válido. Cada fila tiene el número listo para copiar y las acciones de revisión; el contador del menú indica cuántos esperan. Dentro de cada expediente, el número aparece además desglosado por distrito, órgano y especialidad. **Actualizar** abre el CEJ en una miniventana al costado con el número ya puesto; la persona escribe el captcha y el resto se hace solo: el estado y la etapa, el especialista, los escritos y resoluciones nuevos quedan en el expediente, y desde cada resolución se puede calcular el plazo. Los archivos que el CEJ deja descargar se traen solos y quedan **dentro de su actuado**, también los de actuados que ya estaban registrados: se abren desde el historial con *Ver archivo*. *Con archivo* deja a la vista solo esos actuados; los que el CEJ no permite descargar (los escritos y las notas suelen estar así) lo dicen. El visor abre PDF, imágenes y el texto de los Word, también los `.doc` antiguos y `.rtf` que entregan muchos juzgados. **Abrir el CEJ**, dentro del expediente, hace lo mismo pero deja la ventana abierta en el detalle para mirarlo. *Actualizar pendientes* recorre todos los que toca revisar en la misma ventana. Hace falta un [complemento del navegador](#complemento-para-el-cej); sin él, se copia el detalle del CEJ y se pega. El inicio y el correo de los lunes recuerdan qué expedientes llevan tiempo sin revisar (cada 7 días por defecto, configurable).
- **Agregar expedientes desde el CEJ.** *Agregar desde el CEJ* abre el CEJ en blanco: la persona pone el número o los filtros, la parte y el código de la imagen, y al abrir el detalle la aplicación ofrece guardarlo con todo: órgano, juez, especialista, proceso, materia, estado, partes, movimientos y archivos. Solo pregunta quién es el cliente, propone al que se buscó o al que ya es cliente, y lo crea si hace falta. Si el expediente ya estaba, lo actualiza en lugar de duplicarlo.
- **Qué toca hacer.** En cada expediente, la aplicación lee todos los actuados (los del CEJ y los anotados a mano) y dice en qué etapa está el proceso, qué significa cada uno, qué tiene que hacer el estudio, hasta cuándo, qué plazos corren para la otra parte y qué viene después. Distingue más de veinte vías: las civiles, ejecución, no contencioso, alimentos, familia, filiación, violencia, laboral, contencioso administrativo, amparo y hábeas corpus, penal, y los procedimientos administrativo, tributario, notarial y de conciliación. Lo que no abre plazos también se nombra y se explica (herederos, tenencia, reglas de conducta, lanzamiento, exhortos, partes registrales…), y si la sumilla del CEJ no dice qué se decidió, lo busca en la resolución adjunta. Las audiencias y los plazos del cliente que salen de un actuado nuevo se marcan solos en la agenda, y las reprogramaciones los mueven; se puede desactivar en *Ajustes → Agenda*. [Cómo funciona](#lectura-de-los-actuados).
- **Página para el cliente.** Desde el expediente se crea una dirección de solo lectura, con caducidad, para que el cliente vea el estado del asunto, las próximas audiencias y citas, las novedades que el estudio marque como visibles y los documentos que comparta. No necesita cuenta; el estudio puede anularla o generar otra en cualquier momento y ve cuántas veces se abrió.
- **Copia de seguridad en Excel.** El administrador descarga en un solo .xlsx los expedientes, clientes, agenda, actuaciones, horas, escritos, plantillas, la lista de documentos, usuarios y correos enviados, una hoja por apartado, con fechas e importes en formato de Excel.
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

Cuentas de prueba (contraseña `demo`): `rosa@estudio-demo.pe` (administradora), `carlos@estudio-demo.pe` (abogado) y `milagros@estudio-demo.pe` (asistente).

También se puede publicar en GitHub Pages: el flujo `.github/workflows/pages.yml` compila el modo demostración en cada cambio de `main`. Basta con activar *Settings → Pages → Source: GitHub Actions* (en una cuenta gratuita, Pages solo está disponible para repositorios públicos) y relanzar el flujo desde *Actions*. Queda en `https://<usuario>.github.io/bufete/`.

## Puesta en marcha con Supabase

1. Crea un proyecto en [supabase.com](https://supabase.com) e instala la [CLI](https://supabase.com/docs/guides/cli).
2. Aplica el esquema y despliega las funciones:

   ```bash
   supabase link --project-ref <ref-del-proyecto>
   supabase db push
   supabase functions deploy notificar
   supabase functions deploy invitar-usuario
   supabase functions deploy consulta-documento
   supabase functions deploy recordatorios --no-verify-jwt
   supabase functions deploy caso --no-verify-jwt
   ```

3. Configura el correo. Se usa [Resend](https://resend.com); hace falta un dominio verificado.

   ```bash
   supabase secrets set \
     RESEND_API_KEY=re_... \
     CORREO_REMITENTE="Estudio <avisos@tudominio.pe>" \
     NOMBRE_DESPACHO="Nombre del estudio" \
     APP_URL=https://app.tudominio.pe \
     CRON_SECRET=<cadena aleatoria larga>
   ```

4. Activa los recordatorios diarios guardando en Vault (editor SQL) la URL del proyecto y el mismo secreto:

   ```sql
   select vault.create_secret('https://<ref>.supabase.co', 'project_url');
   select vault.create_secret('<el mismo CRON_SECRET>', 'cron_secret');
   ```

   La tarea se ejecuta cada día a las 6:45 de Lima (ver `supabase/migrations/*_recordatorios.sql`).

   `db push` crea también el almacenamiento privado `expedientes` para los documentos. La función `caso` es pública a propósito: atiende la página del cliente y solo responde a una dirección vigente, con los datos que el estudio decidió mostrar; los documentos compartidos se entregan con enlaces firmados de cinco minutos.

5. Configura la consulta de DNI y RUC con tu cuenta de RomSystems. El token queda como secreto del proyecto y no llega al navegador:

   ```bash
   supabase secrets set \
     ROMSYSTEMS_TOKEN=<tu token> \
     ROMSYSTEMS_URL_DNI='https://<endpoint de DNI>/{numero}' \
     ROMSYSTEMS_URL_RUC='https://<endpoint de RUC>/{numero}'
   ```

   `{numero}` se sustituye por el documento. Si el proveedor pide el token en la URL, escribe `{token}` donde vaya; si no, se envía como `Authorization: Bearer`. La respuesta se interpreta en los formatos habituales (`nombres`, `apellidoPaterno`, `razonSocial`, `direccion`, `estado`, `condicion`…, en la raíz o dentro de `data`).

   Sin servidor (modo demostración), la misma conexión se configura en *Ajustes → Consulta DNI y RUC*. Se guarda solo en ese navegador. Si el proveedor no admite llamadas desde el navegador (CORS), usa la función del servidor.

6. En *Authentication → Settings* desactiva el registro público y pon la URL de la aplicación como *Site URL*. Crea el primer usuario desde *Authentication → Users*: será el administrador. El resto se invita desde la propia aplicación.

7. Compila la web con las claves del proyecto:

   ```bash
   cp config/ejemplo.json config/produccion.json   # y rellena URL y clave publicable
   flutter build web --release --dart-define-from-file=config/produccion.json
   ```

   El contenido de `build/web` se sirve como sitio estático (Netlify, Cloudflare Pages, Firebase Hosting, Nginx…). Configura el servidor para que todas las rutas devuelvan `index.html`.

## Complemento para el CEJ

Una página web no puede leer otra, así que la lectura del CEJ la hace un complemento para Chrome, Edge, Brave u Opera de computadora. Se descarga desde la propia aplicación (*Seguimiento CEJ → Instalar el complemento*), que lo arma con la dirección en la que está publicada, y se carga una sola vez desde `chrome://extensions` con *Modo de desarrollador → Cargar descomprimida*. Para repartirlo a todo un estudio conviene publicarlo como no listado en la Chrome Web Store.

- Solo actúa en la ventana del CEJ que abre la aplicación, no en otras pestañas del CEJ. No tiene acceso a ninguna otra página.
- Rellena el número y la casilla *Parte* (los dos apellidos o la razón social del cliente), y los repone si la página los vacía. La *Parte* se puede fijar en el formulario del expediente; si el CEJ no lo encuentra, se corrige en su ventana y la que funcione queda guardada.
- Para agregar un expediente (desde la versión 1.6.0) no rellena nada del buscador: recuerda lo que escribe la persona, solo mientras dura la consulta, y lo repone si la página vuelve vacía tras un código equivocado. Del detalle lee también la tabla de partes (`lib/data/ficha_cej.dart`), guiándose por el tipo de persona de cada fila y no por cómo está hecha la tabla.
- La *Validación de identidad del consultante* se rellena con los datos que cada usuario guarda en *Seguimiento CEJ → Guardar mis datos para el CEJ*. Quedan solo en su navegador (`lib/core/identidad_cej.dart`): no van a la base de datos ni a la copia de Excel, y el complemento no los guarda. La persona los revisa y pulsa *Validar*.
- El captcha y cualquier otra verificación los completa la persona en la página del CEJ. El complemento no los resuelve ni los envía a ningún sitio.
- Después de cada consulta el CEJ apaga su botón *Consultar* un rato. El complemento respeta esa pausa y la avisa en las dos ventanas; si la persona ya escribió el código y pulsa Enter (o el botón apagado), consulta en cuanto el CEJ lo enciende.
- Antes de guardar se comprueba que el detalle sea del mismo expediente. Los archivos que el CEJ deja descargar se traen de uno en uno, con una pausa, y quedan en su actuado: los de lo nuevo y los que falten en actuados ya registrados. Son como mucho 60 al actualizar un expediente y 15 por cada uno al actualizar varios; el resto queda anotado como pendiente y se pide la próxima vez. Si uno falla se pide una vez más y luego se prueba con la descarga normal del navegador; si el CEJ se niega (403 o 429) no se busca otra vía, y dos fallos seguidos detienen la descarga. Lo que no llegó se dice con su motivo y, al actualizar un solo expediente, la ventana del CEJ queda abierta con esos botones marcados en amarillo: la persona los pulsa y cada archivo va a su actuado, aunque ya haya cerrado el resultado. Si el navegador no deja leer lo que bajó, queda en *Descargas/Bufete CEJ/número del expediente* y *Elegir los archivos* los reparte todos juntos por su nombre. El complemento nunca frena lo que la persona pulsa en el CEJ. Un archivo borrado a propósito no vuelve solo.
- El botón *Descargar* de cada movimiento se busca de varias formas (`buscarBotones` en `cej.js`), solo entre lo que la persona puede ver; si el CEJ lo esconde porque la ventana es estrecha, se ensancha un momento. Cuando no se ve ninguno no se da por hecho que no haya archivos: la persona lo señala con un clic, el complemento recuerda cómo es y trae los demás. *Copiar informe técnico* copia cómo está hecha la página, sin datos del expediente, para corregir la búsqueda.
- Si el CEJ cambia de diseño y no se reconoce el detalle, no se anota nada. Si lo que no se entiende es un movimiento suelto, se dice cuántos son y el informe técnico lleva sus etiquetas, sin datos del expediente. Las etiquetas se reconocen aunque lleguen con las tildes mal codificadas (`leerTextoCej` en `lib/core/cej.dart`). Los nombres de las casillas están al principio de cada bloque de `assets/complemento/cej.js`. Al cambiar el complemento hay que subir la versión en `manifest.json` y en `lib/core/complemento.dart`; `versionMinima` solo se sube si la aplicación necesita lo nuevo, porque obliga a cada usuario a reinstalarlo.

## Lectura de los actuados

`lib/core/analisis/` es un motor de reglas, sin servidor ni servicios externos: los actuados no salen del navegador.

- `lenguaje.dart` normaliza la sumilla y saca fechas, horas y plazos; `actos.dart` decide qué ocurrió en cada actuado (unos cien hechos distintos, a quién se dirige, quién lo presentó); `temas.dart` nombra y explica lo que no abre plazos, en cualquier materia; `vias.dart` averigua el tipo de proceso; `analisis.dart` recorre el expediente en orden, abre los deberes con su plazo legal y los cierra con lo que vino después; `agenda.dart` decide qué se marca o se mueve en el calendario.
- Si la sumilla no dice qué se decide, o se calla el plazo, la fecha o el sentido, se lee el archivo del actuado (`lib/data/lectura_archivos.dart`): `lib/core/texto_pdf.dart` saca el texto de los PDF, `word_antiguo.dart` el de los Word y `extracto.dart` se queda con la parte resolutiva. Pasa al traer los archivos del CEJ, al adjuntar uno y al abrir el expediente. Lo que dice la sumilla manda sobre lo que dice el archivo, y lo que sale de este se avisa. Los escaneos y los PDF cifrados no se pueden leer.
- Necesita saber a quién defiende el estudio (*El cliente es*, en el expediente). Si no se sabe, lo pregunta y no marca los plazos que dependen de eso.
- El plazo que escribe la resolución manda sobre el de la ley, salvo en los recursos. Cada plazo cita su norma.
- El CEJ da la fecha de la resolución, no la de la notificación. Hasta que alguien la confirma, el vencimiento se cuenta desde la resolución (sale antes que el real, nunca después) y se avisa.
- Nunca da nada por cumplido en la agenda ni vuelve a crear lo que se borró. Cuando un actuado deja sin sentido un plazo ya marcado, lo dice y espera a que la persona lo quite.
- Lo que no reconoce lo dice, en lugar de adivinar. Una sumilla puede callar algo importante: hay que leer la resolución.
- `test/datos/actuados.txt` guarda más de 1.100 sumillas inventadas, con la redacción de los juzgados y su lectura. Para enseñarle una redacción nueva, se añade ahí y se ajusta `actos.dart` (o `temas.dart`) hasta que todas pasen.

## Estructura

```
lib/
  core/        lectura de los actuados (analisis/), cómputo de plazos y plazos
               legales, plantillas, importes en letras,
               Word (.docx), importación de modelos, lectura de membretes,
               lectura del CEJ, Excel (.xlsx), consulta de DNI/RUC, .ics, tema
  data/        modelos, repositorio (Supabase y demostración), providers
  features/    una carpeta por sección de la aplicación
  widgets/     componentes comunes
supabase/
  migrations/  esquema, RLS, auditoría, plantillas iniciales, cron y documentos
  functions/   notificar, invitar-usuario, consulta-documento, recordatorios
               y caso (página del cliente) (Deno)
assets/
  membretes/   dos membretes de ejemplo (.docx)
  ejemplos/    documentos ficticios para la demostración (.pdf)
  complemento/ extensión del navegador para el CEJ
test/          lectura de actuados, plazos, plazos legales, plantillas, importes en letras, documento,
               membretes, consulta, importación de Word, CEJ, Excel y página del cliente
```

## Notas

- El cómputo de plazos sigue el criterio del artículo 147 del Código Procesal Civil: el plazo empieza al día siguiente de la notificación y solo corren los días hábiles. Los días no laborables que decreten el Gobierno o la Corte Superior se añaden en *Ajustes*. Comprueba siempre los vencimientos críticos.
- Los plazos legales propuestos son una ayuda: la tabla recoge los plazos generales de cada norma, pero manda lo que diga la resolución notificada (un juez puede fijar otro plazo) y las normas especiales. Revisa siempre el resultado antes de guardarlo.
- El CEJ no tiene una API pública y pide resolver un captcha en cada consulta. No se intenta saltarlo: lo escribe siempre la persona, y nada se consulta sin que ella lo pida. Las disposiciones de la Fiscalía no están en el CEJ.
- La copia en Excel no incluye los archivos subidos (la hoja *Archivos* los lista). Contiene datos personales: guárdala en un lugar seguro.
- En la demostración, los documentos y la página del cliente viven en el navegador donde se crearon: la dirección para el cliente solo se abre desde ese mismo navegador.
- Las plantillas se editan en *Escritos → Plantillas* con un marcado sencillo: `{{dato}}`, `{{monto:moneda}}`, `{{monto:letras}}` (el mismo dato en letras, con una sola casilla), `{{vendedor_dni:dni}}`, `{{empresa_ruc:ruc}}`, `{{fecha_firma:fecha}}`; `>>` alinea a la derecha (sumilla), `^^` centra y `- ` hace viñeta; `**negrita**` y `++subrayado++`.
- Los atajos cambian con el idioma de Word (en español, Ctrl+N es negrita, Ctrl+S subraya y Ctrl+G guarda); se elige en la lista de F1 y queda en el navegador. En una pestaña, el navegador no cede Ctrl+N ni Ctrl+T: están Ctrl+Alt+N y Ctrl+Alt+T, o se instala la web como aplicación. Las teclas se definen en `lib/features/escritos/editor/atajos.dart`.
- El Word sin membrete sale en A4 con márgenes de 2,5 cm (3 cm el izquierdo). Con membrete se respetan los del archivo subido. Si se cambian en la regla, la vista previa, el Word y el PDF salen con los nuevos; la regla no deja que el texto tape la cabecera ni el pie del membrete.
- El generador de PDF se carga de forma diferida: no pesa en la primera carga de la aplicación.
- Las tipografías (Public Sans y Source Serif 4, licencia OFL) van incluidas y recortadas al juego de caracteres latino.
