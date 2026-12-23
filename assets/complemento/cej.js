// Se ejecuta en las páginas del CEJ, pero solo actúa en la ventana que abrió
// Bufete. Pone el número del expediente, espera a que la persona escriba el
// captcha y pida la consulta, y lee el detalle que devuelve la página.
//
// No resuelve ni envía a ningún sitio el captcha ni otra verificación del CEJ:
// eso lo hace la persona aquí. Si guardó en Bufete sus datos de identidad, se
// escriben en la ventana que los pide, y ella los confirma con «Validar».
(async () => {
  'use strict';

  const pedir = (m) => chrome.runtime.sendMessage({ de: 'cej', ...m }).catch(() => null);
  const consulta = await pedir({ tipo: 'inicio' });
  if (!consulta?.id) return;

  const { id, numero } = consulta;
  const CODIGO = [numero.expediente, numero.anio, numero.incidente, numero.distrito, numero.organo, numero.especialidad, numero.juzgado].join('-');
  const avisar = (tipo, datos = {}) => pedir({ tipo, id, ...datos });
  // Con la ventana tapada por otra, el navegador frena los relojes de la página
  // (llega a dejarlos en uno por minuto). Los del complemento siguen a su ritmo.
  const dormir = async (ms) => {
    if (document.hidden && (await pedir({ tipo: 'espera', ms }))?.ok) return;
    await new Promise((r) => setTimeout(r, ms));
  };
  const $ = (s) => document.querySelector(s);
  const $$ = (s, raiz = document) => [...raiz.querySelectorAll(s)];
  const seVe = (el) => Boolean(el) && el.getClientRects().length > 0 && getComputedStyle(el).visibility !== 'hidden';
  const limpio = (s) => (s ?? '').replace(/[\s\u00a0]+/g, ' ').trim();

  // ---- Aviso al pie de la ventana --------------------------------------------

  let pie;
  /// [accion] es un botón: { texto, hacer }. [reloj], lo que va cambiando solo.
  function decir(texto, { accion, reloj = '' } = {}) {
    if (!pie?.caja.isConnected) {
      const caja = document.createElement('div');
      caja.id = 'bufete-aviso';
      const sombra = caja.attachShadow({ mode: 'closed' });
      sombra.innerHTML = `<style>
        div { position: fixed; inset: auto 0 0 0; z-index: 2147483647; background: #1E2530; color: #fff;
          font: 14px/1.45 system-ui, sans-serif; padding: 10px 14px; border-top: 3px solid #7B2D35;
          display: flex; flex-wrap: wrap; align-items: center; gap: 8px 14px; }
        p { margin: 0; flex: 1 1 320px; }
        b { font-weight: 600; margin-right: 6px; }
        i { font-style: normal; opacity: .75; margin-left: 6px; }
        button { font: inherit; font-weight: 600; color: #1E2530; background: #fff; border: 0; border-radius: 6px;
          padding: 7px 14px; cursor: pointer; }
        button:focus-visible { outline: 3px solid #E8A0A8; outline-offset: 2px; }
        [hidden] { display: none; }
      </style><div><p><span role="status"><b></b><span></span></span><i aria-hidden="true"></i></p><button type="button" hidden></button></div>`;
      sombra.querySelector('b').textContent = `Bufete · ${CODIGO}`;
      const boton = sombra.querySelector('button');
      boton.addEventListener('click', (e) => e.isTrusted && pie.accion?.hacer());
      pie = { caja, boton, texto: sombra.querySelector('span span'), reloj: sombra.querySelector('i') };
      document.documentElement.append(caja);
    }
    const cambiar = (el, t) => el.textContent !== t && (el.textContent = t);
    cambiar(pie.texto, texto);
    cambiar(pie.reloj, reloj);
    cambiar(pie.boton, accion?.texto ?? '');
    pie.boton.hidden = !accion;
    pie.accion = accion;
  }

  let ultimaFase;
  function fase(nombre, texto, detalle, pie) {
    decir(texto, pie);
    const marca = `${nombre}|${detalle ?? ''}`;
    if (marca === ultimaFase) return;
    ultimaFase = marca;
    avisar('fase', { fase: nombre, detalle });
  }

  // ---- Formulario ------------------------------------------------------------

  const CASILLAS = [
    ['#cod_expediente', numero.expediente, 'N° de expediente'],
    ['#cod_anio', numero.anio, 'Año'],
    ['#cod_incidente', numero.incidente, 'Incidente'],
    ['#cod_distprov', numero.distrito, 'Distrito judicial'],
    ['#cod_organo', numero.organo, 'Órgano'],
    ['#cod_especialidad', numero.especialidad, 'Especialidad'],
    ['#cod_instancia', numero.juzgado, 'Juzgado'],
  ];

  /// Escribe el valor como lo haría la persona, para que la página se entere.
  function poner(el, valor) {
    if (!el) return false;
    if (el.tagName === 'SELECT') {
      const igual = (v) => v === valor || (/^\d+$/.test(v) && /^\d+$/.test(valor) && Number(v) === Number(valor));
      const opcion = [...el.options].find((o) => igual(o.value.trim()));
      if (!opcion) return false;
      el.value = opcion.value;
    } else {
      el.value = valor;
    }
    for (const tipo of ['input', 'change', 'blur']) el.dispatchEvent(new Event(tipo, { bubbles: true }));
    return true;
  }

  async function rellenar() {
    if (!seVe($('#cod_expediente'))) {
      const pestana = $$('a, button, [role=tab]').find((a) => /por c[oó]digo de expediente/i.test(`${a.title} ${a.textContent}`));
      pestana?.click();
      await dormir(400);
    }
    const faltan = [];
    for (const [selector, valor, nombre] of CASILLAS) {
      // Algunas listas se cargan después de elegir la anterior.
      let puesto = false;
      for (let i = 0; i < 12 && !puesto; i++) {
        if (i) await dormir(350);
        puesto = poner($(selector), valor);
      }
      if (!puesto) faltan.push(nombre);
    }
    const captcha = $('#codigoCaptcha');
    captcha?.scrollIntoView({ block: 'center' });
    captcha?.focus({ preventScroll: true });
    return faltan;
  }

  /// La página vació alguna casilla del número, por ejemplo al validar la identidad.
  const seVacio = () => CASILLAS.some(([selector]) => {
    const el = $(selector);
    return el && el !== document.activeElement && !limpio(el.value);
  });

  // ---- Pausa entre consultas -------------------------------------------------

  // Después de cada consulta el CEJ apaga «Consultar» un rato y lo enciende él
  // mismo. Esa pausa se respeta: aquí solo se avisa y, si la persona ya escribió
  // el código y pidió consultar, se pulsa cuando el CEJ lo permite.
  const PAUSA_LARGA = 120000;
  const consultar = () => $('#consultarExpedientes');
  const apagado = (b) => b.matches(':disabled, .disabled, [aria-disabled="true"]') || getComputedStyle(b).pointerEvents === 'none';
  const enPausa = () => seVe(consultar()) && apagado(consultar());

  /// El código escrito y la imagen a la que responde.
  const loEscrito = () => {
    const codigo = limpio($('#codigoCaptcha')?.value);
    return codigo && `${codigo}|${$('#captcha_image')?.src ?? ''}`;
  };

  let apagadoDesde = 0;
  let estuvoEncendido = false;
  let pedida = null;

  /// Nulo si se puede consultar; si no, en qué punto de la pausa está.
  function pausa() {
    if (!enPausa()) {
      estuvoEncendido ||= seVe(consultar());
      apagadoDesde = 0;
      return null;
    }
    apagadoDesde ||= Date.now();
    const lleva = Date.now() - apagadoDesde;
    // Recién pulsado, la página está consultando.
    if (estuvoEncendido && lleva < 4000) return 'consultando';
    return lleva > PAUSA_LARGA ? 'larga' : 'corta';
  }

  function pedirConsulta() {
    pedida = loEscrito() || null;
    if (pedida) avisarPausa('corta');
    else $('#codigoCaptcha')?.focus();
  }

  const alFormulario = () => location.assign('/cej/forms/busquedaform.html');

  function avisarPausa(estado) {
    const lleva = Math.round((Date.now() - apagadoDesde) / 1000);
    const reloj = `Lleva ${lleva < 60 ? '' : `${Math.floor(lleva / 60)} min `}${lleva % 60} s.`;
    if (estado === 'larga') {
      return fase(
        'pausa_larga',
        'El CEJ lleva más de 2 minutos con «Consultar» apagado. Puedes seguir esperando, o recargar la página y escribir un código nuevo.',
        undefined,
        { reloj, accion: { texto: 'Recargar la página', hacer: alFormulario } },
      );
    }
    // Si la página dice cuánto hay que esperar, se repite tal cual.
    const cartel = $$('p, div, span, label, td, li, strong, b, small')
      .filter((el) => seVe(el) && /vuelva a habilitarse|nueva consulta (en|dentro|cuando)/i.test(el.innerText) && /\d/.test(el.innerText))
      .at(-1);
    const espera = cartel && limpio(cartel.innerText).length < 240 ? ` El CEJ dice: «${limpio(cartel.innerText)}»` : '';
    const texto = pedida
      ? 'Anotado: en cuanto el CEJ encienda «Consultar», se consulta solo. No recargues la página.'
      : 'El CEJ apaga «Consultar» un momento después de cada consulta. Escribe el código y pulsa Enter: se consultará solo en cuanto lo encienda.';
    fase('pausa', texto + espera, texto + espera, {
      reloj,
      accion: !pedida && loEscrito() ? { texto: 'Consultar en cuanto se pueda', hacer: pedirConsulta } : undefined,
    });
  }

  // Con el botón apagado, Enter o un clic sobre él dejan la consulta pedida.
  document.addEventListener(
    'keydown',
    (e) => {
      if (!e.isTrusted || e.key !== 'Enter' || e.target.id !== 'codigoCaptcha' || !enPausa()) return;
      e.preventDefault();
      e.stopPropagation();
      pedirConsulta();
    },
    true,
  );
  document.addEventListener(
    'pointerdown',
    (e) => {
      const b = consultar();
      if (!e.isTrusted || !seVe(b) || e.target.id === 'bufete-aviso' || cajaIdentidad()) return;
      const c = b.getBoundingClientRect();
      if (e.clientX < c.left || e.clientX > c.right || e.clientY < c.top || e.clientY > c.bottom) return;
      // Encendido, el clic ya lo atiende la página.
      if (apagado(b)) pedirConsulta();
      else pedida = null;
    },
    true,
  );
  // Al volver atrás, la página reaparece como quedó: la espera empieza de nuevo.
  window.addEventListener('pageshow', (e) => {
    if (e.persisted) [apagadoDesde, estuvoEncendido, pedida] = [0, false, null];
  });

  // ---- Validación de identidad del consultante -------------------------------

  /// La ventana que pide el documento de quien consulta, si está a la vista.
  function cajaIdentidad() {
    const casilla = $('#numDocumento');
    if (seVe(casilla)) return casilla.closest('.modal, [role=dialog]') ?? casilla.closest('form') ?? document.body;
    return $$('.modal, [role=dialog]').find(
      (m) => seVe(m) && /validaci[oó]n de identidad/i.test(m.innerText) && $$('select, input', m).some(seVe),
    );
  }

  /// La casilla que va detrás de una etiqueta, por si cambian los nombres internos.
  function casillaTras(caja, patron) {
    let etiqueta = '';
    const paseo = document.createTreeWalker(caja, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT);
    while (paseo.nextNode()) {
      const n = paseo.currentNode;
      if (n.nodeType === Node.TEXT_NODE) {
        if (!n.parentElement.closest('select, button, script, style')) etiqueta += ` ${limpio(n.data)}`;
      } else if (n.matches('select, input:not([type=hidden], [type=button], [type=submit])')) {
        if (seVe(n) && patron.test(`${etiqueta} ${n.placeholder ?? ''} ${n.title}`)) return n;
        etiqueta = '';
      }
    }
    return null;
  }

  let identidadPuesta = false;
  let faltaIdentidad = [];

  async function ponerIdentidad(d) {
    const caja = cajaIdentidad();
    if (!caja) return;
    const casilla = (selector, patron) => (seVe($(selector)) ? $(selector) : casillaTras(caja, patron));
    const faltan = [];

    const tipo = casilla('#tipoDocumento', /tipo de documento/i);
    const nombre = d.tipo === 'ce' ? /extranjer/i : /nacional|\bdni\b/i;
    const opcion = [...(tipo?.options ?? [])].find((o) => nombre.test(o.text));
    if (!opcion) faltan.push('Tipo de documento');
    else if (tipo.value !== opcion.value) poner(tipo, opcion.value.trim());
    // Según el tipo, la página muestra unas casillas u otras.
    await dormir(500);

    const fecha = (iso) => (el) => (el.type === 'date' ? iso : iso.split('-').reverse().join('/'));
    const datos = [
      ['Número de documento', () => casilla('#numDocumento', /n[uú]mero|n[°º]/i), () => d.numero],
      ['Fecha de emisión', () => casilla('#fechaEmision', /emisi[oó]n/i), fecha(d.emision)],
      ['Fecha de nacimiento', () => casilla('#fechaNacimiento', /nacimiento/i), fecha(d.nacimiento)],
    ];
    // El código de verificación no siempre se pide.
    const verificador = () => casilla('#codVerificacion', /verificaci[oó]n|verificador/i);
    if (verificador()) {
      if (d.verificador) datos.push(['Código de verificación', verificador, () => d.verificador]);
      else if (!limpio(verificador().value)) faltan.push('Código de verificación');
    }
    const puesto = (el, valor) => el.value.toUpperCase() === valor(el).toUpperCase();
    for (const [, buscar, valor] of datos) {
      const el = buscar();
      if (el) poner(el, valor(el));
    }
    // Se comprueba al final: la página puede vaciar una casilla al cambiar otra.
    await dormir(300);
    for (const [etiqueta, buscar, valor] of datos) {
      const el = buscar();
      if (el && !puesto(el, valor)) poner(el, valor(el));
      if (!el || !puesto(el, valor)) faltan.push(etiqueta);
    }
    ($('#btnValidarConsultante') ??
      $$('button, input[type=button], input[type=submit]', caja).find((b) => /^validar$/i.test(limpio(b.textContent || b.value)))
    )?.focus();
    faltaIdentidad = faltan;
    identidadPuesta = true;
  }

  // ---- Lista de resultados ---------------------------------------------------

  const PATRON = /\b(\d{5})-(\d{4})-(\d{1,3})-(\d{4})-([A-Z]{2})-([A-Z]{2})-(\d{1,2})\b/g;
  const codigosEn = (texto) =>
    [...new Set([...(texto ?? '').toUpperCase().matchAll(PATRON)].map((m) => [...m.slice(1, 7), m[7].padStart(2, '0')].join('-')))];

  /// Botones que abren el detalle, cada uno con el número que tiene al lado.
  function resultados() {
    const botones = $$('form[action*="detalleform"]').map((f) => $$('button, input[type=submit], input[type=image], a', f).find(seVe)).filter(Boolean);
    return botones.map((boton) => {
      for (let n = boton, i = 0; n && i < 7; n = n.parentElement, i++) {
        const c = codigosEn(n.innerText);
        if (c.length) return { boton, codigo: c.length === 1 ? c[0] : null };
      }
      return { boton, codigo: null };
    });
  }

  // ---- Detalle ---------------------------------------------------------------

  const esPanel = 'div[id^="pnlSeguimiento"]';
  const paneles = () => $$(esPanel).filter((p) => /^pnlSeguimiento\d+$/.test(p.id));
  const VENTANAS = '.modal, [id^="myModal"], script, style, noscript, #bufete-aviso';

  /// El texto de una casilla en una sola línea. Un salto o un párrafo separa
  /// palabras, igual que al copiar la página; así coincide con lo pegado a mano.
  function valorDe(el) {
    let texto = '';
    for (const n of el.childNodes) {
      if (n.nodeType === Node.TEXT_NODE) texto += n.data;
      else if (n.nodeType !== Node.ELEMENT_NODE || n.matches(VENTANAS)) continue;
      else if (/^(BR|P|DIV|LI|UL|OL|TR|TD|TABLE)$/.test(n.tagName)) texto += ` ${valorDe(n)} `;
      else texto += valorDe(n);
    }
    return texto;
  }

  /// «Etiqueta:⇥valor», una por línea.
  function pares(raiz, omitir) {
    const lineas = [];
    for (const etiqueta of $$('.roptionss, .celdaGridN', raiz)) {
      if (etiqueta.closest(VENTANAS) || (omitir && etiqueta.closest(omitir))) continue;
      let valor = etiqueta.nextElementSibling;
      while (valor && !valor.matches('.fleft, [class*="celdaGrid"], .roptionss')) valor = valor.nextElementSibling;
      // La etiqueta siguiente: esta no tenía valor.
      if (!valor || valor.matches('.roptionss, .celdaGridN')) continue;
      const nombre = limpio(etiqueta.textContent).replace(/\s*:$/, '');
      if (nombre) lineas.push(`${nombre}:\t${limpio(valorDe(valor))}`);
    }
    return lineas.join('\n');
  }

  /// Todo el texto, aunque el paginador del CEJ lo tenga oculto.
  function textoDe(raiz) {
    const lineas = [];
    const paseo = document.createTreeWalker(raiz, NodeFilter.SHOW_TEXT);
    while (paseo.nextNode()) {
      const n = paseo.currentNode;
      const t = limpio(n.data);
      if (t && !n.parentElement.closest(VENTANAS)) lineas.push(t);
    }
    return lineas.join('\n');
  }

  // Al lado de cada «Descargar» el CEJ pone otro oculto, que no lleva a ningún
  // documento: ese no se toca. Un recuadro de otra página de la lista está
  // oculto entero, y sus enlaces sí valen.
  const aLaVista = (el, panel) => {
    const e = getComputedStyle(el);
    return e.display !== 'none' && e.visibility === getComputedStyle(panel).visibility && el.ariaHidden !== 'true' && !/nid=falso/i.test(el.href ?? '');
  };

  /// El enlace «Descargar» que ve la persona en el recuadro del movimiento.
  const enlace = (panel) =>
    $$('a.aDescarg[href], a[href*="documentoD."]', panel).find((a) => aLaVista(a, panel) && new URL(a.href, location.href).origin === location.origin);

  /// El recuadro dice «Descargar», pero no se reconoce adónde lleva.
  const sinReconocer = (panel) =>
    !enlace(panel) && $$('a, button, input', panel).some((el) => /^descargar/i.test(limpio(el.textContent || el.value || el.title)) && aLaVista(el, panel));

  const esDetalle = () => paneles().length > 0 || (/reporte de expediente/i.test(document.body?.innerText ?? '') && !resultados().length);

  let recuadros = [];
  async function enviarDetalle() {
    recuadros = paneles();
    const movimientos = recuadros.map((p) => {
      const leido = pares(p);
      return { texto: /^fecha de /im.test(leido) ? leido : textoDe(p), documento: Boolean(enlace(p)) };
    });
    const pagina = document.body.innerText;
    const general = pares(document, esPanel);
    const cabecera = /^expediente/im.test(general) ? general : pagina;
    await avisar('detalle', {
      cabecera,
      movimientos,
      sinReconocer: recuadros.filter(sinReconocer).length,
      codigo: codigosEn(cabecera)[0] ?? codigosEn(pagina)[0] ?? null,
      // Solo si no se reconocen los recuadros: se lee como texto pegado.
      pagina: movimientos.length ? '' : pagina,
    });
  }

  // ---- Documentos ------------------------------------------------------------

  const MAXIMO = 25 * 1024 * 1024;
  const aBase64 = (blob) =>
    new Promise((bien, mal) => {
      const lector = new FileReader();
      lector.onload = () => bien(String(lector.result).split(',')[1] ?? '');
      lector.onerror = () => mal(lector.error);
      lector.readAsDataURL(blob);
    });

  /// Un motivo que no cambia por pedirlo otra vez.
  const definitivo = (texto) => Object.assign(new Error(texto), { definitivo: true });

  async function bajar(direccion, saltos = 1) {
    const r = await fetch(direccion, { credentials: 'include', signal: AbortSignal.timeout(60000) });
    if (r.status === 403 || r.status === 429) throw definitivo(`el CEJ no dejó descargarlo (${r.status})`);
    if (!r.ok) throw new Error(`el CEJ respondió ${r.status}`);
    const blob = await r.blob();
    if (/text\/html/i.test(r.headers.get('content-type') ?? blob.type)) {
      // A veces el enlace lleva a una página que muestra el documento.
      const html = new DOMParser().parseFromString(await blob.text(), 'text/html');
      const visor = html.querySelector('iframe[src], embed[src], object[data]');
      const destino = visor && new URL(visor.getAttribute('src') ?? visor.getAttribute('data'), r.url);
      if (saltos && destino?.origin === location.origin) return bajar(destino.href, saltos - 1);
      html.querySelectorAll('script, style, noscript').forEach((n) => n.remove());
      const dice = limpio(html.body?.textContent || html.title).slice(0, 90);
      throw new Error(dice ? `en vez del archivo, el CEJ respondió «${dice}»` : 'el CEJ no entregó el archivo');
    }
    if (!blob.size) throw new Error('el archivo está vacío');
    if (blob.size > MAXIMO) throw definitivo('el archivo pesa más de 25 MB');
    return blob;
  }

  /// Un fallo suelto suele ser pasajero: se pide una vez más.
  async function traer(direccion) {
    try {
      return await bajar(direccion);
    } catch (e) {
      if (e.definitivo) throw e;
      await dormir(2500);
      return bajar(direccion);
    }
  }

  let descargando = false;
  let parar = false;
  async function descargar(indices) {
    if (descargando) return;
    descargando = true;
    parar = false;
    let traidos = 0;
    for (const [n, indice] of indices.entries()) {
      if (n) await dormir(1000);
      if (parar) break;
      decir(`Trayendo el archivo ${n + 1} de ${indices.length}… No cierres esta ventana.`);
      try {
        const a = recuadros[indice] && enlace(recuadros[indice]);
        if (!a) throw new Error('el enlace ya no está');
        const datos = await aBase64(await traer(a.href));
        if (parar) break;
        traidos++;
        await avisar('documento', { indice, datos });
      } catch (e) {
        const lento = e?.name === 'TimeoutError' || e?.name === 'AbortError';
        await avisar('documento', { indice, error: lento ? 'el CEJ tardó demasiado' : String(e?.message ?? e) });
      }
    }
    descargando = false;
    decir(
      traidos === indices.length
        ? 'Listo. Los movimientos ya están en Bufete.'
        : `Los movimientos ya están en Bufete. Archivos traídos: ${traidos} de ${indices.length}. Los demás puedes bajarlos aquí con «Descargar».`,
    );
    await avisar('documentos_fin');
  }

  chrome.runtime.onMessage.addListener((m) => {
    if (m?.id !== id) return;
    if (m.tipo === 'documentos') descargar(m.indices);
    if (m.tipo === 'parar') parar = true;
    if (m.tipo === 'identidad') ponerIdentidad(m.datos);
  });

  // ---- Bucle: qué página hay delante -----------------------------------------

  let rellenos = 0;
  let faltan = [];
  let parte = consulta.parte;
  let abierto = 0;
  let quieto = 0;

  async function mirar() {
    if (esDetalle()) {
      // La página puede seguir pintando recuadros: se espera a que no cambie.
      const n = paneles().length;
      if (document.readyState !== 'complete' || n !== quieto) {
        quieto = n;
        fase('leyendo', 'Leyendo el expediente…');
        return true;
      }
      await enviarDetalle();
      decir('Expediente leído. Pasando los movimientos a Bufete…');
      return false;
    }

    // Algunas consultas piden identificar a quien consulta.
    if (cajaIdentidad()) {
      if (!identidadPuesta) {
        fase('identidad', 'El CEJ pide validar tu identidad. Completa tus datos y pulsa «Validar».');
      } else if (faltaIdentidad.length) {
        const falta = faltaIdentidad.join(', ');
        fase('identidad_lista', `Completa ${falta} y pulsa «Validar».`, falta);
      } else {
        fase('identidad_lista', 'Tus datos ya están puestos. Revísalos y pulsa «Validar».');
      }
      return true;
    }
    identidadPuesta = false;

    const lista = resultados();
    if (lista.length) {
      const mio = lista.find((r) => r.codigo === CODIGO) ?? (lista.length === 1 && !lista[0].codigo ? lista[0] : null);
      if (!mio) {
        fase('elegir', 'El número exacto no está en la lista. Abre tú el que corresponda.');
      } else if (Date.now() - abierto > 20000) {
        abierto = Date.now();
        fase('leyendo', 'Expediente encontrado. Abriendo el detalle…');
        mio.boton.click();
      }
      return true;
    }

    const sinResultados = /no se encontr[oó]|no se encontraron|no existen? (registros|resultados|expediente)/i.test(
      document.body?.innerText ?? '',
    );
    const casilla = $('#cod_expediente');
    if (casilla) {
      // Tras un captcha equivocado la página puede volver con todo escrito, o vacía.
      if (rellenos < 6 && ((!rellenos && casilla.value !== numero.expediente) || seVacio())) {
        rellenos++;
        faltan = await rellenar();
      }
      const casillaParte = $('#parte');
      if (parte && casillaParte !== document.activeElement && !limpio(casillaParte?.value)) poner(casillaParte, parte);
      const actual = limpio(casillaParte?.value);
      if (actual && actual !== parte) {
        parte = actual;
        await avisar('parte', { parte: actual.slice(0, 80) });
      }
      const espera = pausa();
      // Con otro código u otra imagen, lo pedido ya no vale.
      if (pedida && pedida !== loEscrito()) pedida = null;
      if (!espera && pedida) {
        pedida = null;
        decir('Consultando al CEJ…');
        consultar().click();
      } else if (espera === 'consultando') {
        decir('Consultando al CEJ…');
      } else if (espera && (pedida || !sinResultados)) {
        avisarPausa(espera);
      } else if (sinResultados) {
        const luego = espera ? 'y vuelve a consultar en un momento, cuando el CEJ encienda «Consultar».' : 'y vuelve a consultar.';
        fase('sin_resultados', `Sin resultados. Revisa la casilla «Parte» (los dos apellidos o la razón social) ${luego}`);
      } else if (faltan.length) {
        fase('captcha', `Completa ${faltan.join(', ')}, escribe el código de la imagen y pulsa «Consultar».`, faltan.join(', '));
      } else {
        fase('captcha', 'Escribe el código de la imagen y pulsa «Consultar». Lo demás se hace solo.');
      }
      return true;
    }

    if (sinResultados) {
      fase('sin_resultados', 'Sin resultados. Vuelve al formulario, revisa la casilla «Parte» y consulta otra vez.', undefined, {
        accion: { texto: 'Volver al formulario', hacer: alFormulario },
      });
      return true;
    }
    if (/\b403\b|forbidden|acceso denegado|access denied/i.test(`${document.title} ${document.body?.innerText.slice(0, 400) ?? ''}`)) {
      fase('rechazado', 'El CEJ rechazó la conexión. Espera unos minutos y pulsa «Reintentar» en Bufete.');
      return true;
    }
    fase('verificacion', 'Completa la verificación que pide el CEJ, o espera a que cargue la página.');
    return true;
  }

  while (chrome.runtime?.id && (await mirar())) await dormir(600);
})();
