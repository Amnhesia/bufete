// Se ejecuta en las páginas del CEJ, pero solo actúa en la ventana que abrió
// Bufete. Pone el número del expediente, espera a que la persona escriba el
// captcha y pulse «Consultar», y lee el detalle que devuelve la página.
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
  const dormir = (ms) => new Promise((r) => setTimeout(r, ms));
  const $ = (s) => document.querySelector(s);
  const $$ = (s, raiz = document) => [...raiz.querySelectorAll(s)];
  const seVe = (el) => Boolean(el) && el.getClientRects().length > 0 && getComputedStyle(el).visibility !== 'hidden';
  const limpio = (s) => (s ?? '').replace(/[\s\u00a0]+/g, ' ').trim();

  // ---- Aviso al pie de la ventana --------------------------------------------

  let pie;
  function decir(texto) {
    if (!pie?.isConnected) {
      const caja = document.createElement('div');
      caja.id = 'bufete-aviso';
      const sombra = caja.attachShadow({ mode: 'closed' });
      sombra.innerHTML = `<style>
        div { position: fixed; inset: auto 0 0 0; z-index: 2147483647; background: #1E2530; color: #fff;
          font: 14px/1.45 system-ui, sans-serif; padding: 10px 14px; border-top: 3px solid #7B2D35; }
        b { font-weight: 600; margin-right: 6px; }
      </style><div role="status"><b></b><span></span></div>`;
      sombra.querySelector('b').textContent = `Bufete · ${CODIGO}`;
      pie = caja;
      pie.span = sombra.querySelector('span');
      document.documentElement.append(caja);
    }
    if (pie.span.textContent !== texto) pie.span.textContent = texto;
  }

  let ultimaFase;
  function fase(nombre, texto, detalle) {
    decir(texto);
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

  /// El enlace «Descargar» que ve la persona en el recuadro del movimiento.
  function enlace(panel) {
    return $$('a.aDescarg[href]', panel).find((a) => {
      const e = getComputedStyle(a);
      return e.display !== 'none' && e.visibility !== 'hidden' && a.ariaHidden !== 'true' && new URL(a.href, location.href).origin === location.origin;
    });
  }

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

  async function bajar(direccion, saltos = 1) {
    const r = await fetch(direccion, { credentials: 'include', signal: AbortSignal.timeout(60000) });
    if (!r.ok) throw new Error(`el CEJ respondió ${r.status}`);
    const blob = await r.blob();
    if (/text\/html/i.test(r.headers.get('content-type') ?? blob.type)) {
      // A veces el enlace lleva a una página que muestra el documento.
      const html = new DOMParser().parseFromString(await blob.text(), 'text/html');
      const visor = html.querySelector('iframe[src], embed[src], object[data]');
      const destino = visor && new URL(visor.getAttribute('src') ?? visor.getAttribute('data'), r.url);
      if (!saltos || destino?.origin !== location.origin) throw new Error('el CEJ no entregó el archivo');
      return bajar(destino.href, saltos - 1);
    }
    if (!blob.size) throw new Error('el archivo está vacío');
    if (blob.size > MAXIMO) throw new Error('el archivo pesa más de 25 MB');
    return blob;
  }

  let descargando = false;
  async function descargar(indices) {
    if (descargando) return;
    descargando = true;
    for (const [n, indice] of indices.entries()) {
      decir(`Trayendo el documento ${n + 1} de ${indices.length}…`);
      try {
        const a = recuadros[indice] && enlace(recuadros[indice]);
        if (!a) throw new Error('el enlace ya no está');
        await avisar('documento', { indice, datos: await aBase64(await bajar(a.href)) });
      } catch (e) {
        await avisar('documento', { indice, error: String(e?.message ?? e) });
      }
      if (n < indices.length - 1) await dormir(1000);
    }
    descargando = false;
    decir('Listo. Los movimientos ya están en Bufete.');
    await avisar('documentos_fin');
  }

  chrome.runtime.onMessage.addListener((m) => {
    if (m?.id !== id) return;
    if (m.tipo === 'documentos') descargar(m.indices);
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
      if (sinResultados) {
        fase('sin_resultados', 'Sin resultados. Revisa la casilla «Parte» (los dos apellidos o la razón social) y vuelve a consultar.');
      } else if (faltan.length) {
        fase('captcha', `Completa ${faltan.join(', ')}, escribe el código de la imagen y pulsa «Consultar».`, faltan.join(', '));
      } else {
        fase('captcha', 'Escribe el código de la imagen y pulsa «Consultar». Lo demás se hace solo.');
      }
      return true;
    }

    if (sinResultados) {
      fase('sin_resultados', 'Sin resultados. Vuelve atrás, revisa la casilla «Parte» y consulta otra vez.');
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
