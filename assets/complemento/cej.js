// Se ejecuta en las páginas del CEJ, pero solo actúa en la ventana que abrió
// Bufete. Pone el número del expediente, espera a que la persona escriba el
// captcha y pida la consulta, y lee el detalle que devuelve la página. Para
// agregar un expediente nuevo, el número y los filtros los pone la persona.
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
  /// Sin número: la persona busca un expediente que todavía no está en Bufete.
  const libre = !numero;
  let codigo = libre
    ? ''
    : [numero.expediente, numero.anio, numero.incidente, numero.distrito, numero.organo, numero.especialidad, numero.juzgado].join('-');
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
  /// Cada una de las [acciones] es un botón: { texto, hacer }. [reloj], lo que
  /// va cambiando solo.
  function decir(texto, { acciones = [], reloj = '' } = {}) {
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
        .b { display: flex; flex-wrap: wrap; gap: 8px; }
        .b:empty { display: none; }
      </style><div><p><span role="status"><b></b><span></span></span><i aria-hidden="true"></i></p><span class="b"></span></div>`;
      pie = {
        caja,
        titulo: sombra.querySelector('b'),
        botones: sombra.querySelector('.b'),
        texto: sombra.querySelector('span span'),
        reloj: sombra.querySelector('i'),
      };
      document.documentElement.append(caja);
      // Para que lo último de la página no quede tapado al llegar abajo.
      if (document.body) document.body.style.paddingBottom = '130px';
    }
    const cambiar = (el, t) => el.textContent !== t && (el.textContent = t);
    cambiar(pie.titulo, `Bufete · ${codigo || 'Expediente nuevo'}`);
    cambiar(pie.texto, texto);
    cambiar(pie.reloj, reloj);
    pie.acciones = acciones;
    // Solo se rehacen si cambian: así no se pierde el foco ni un clic a medias.
    if ([...pie.botones.children].map((b) => b.textContent).join('|') === acciones.map((a) => a.texto).join('|')) return;
    pie.botones.replaceChildren(
      ...acciones.map(({ texto: t }, i) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.textContent = t;
        b.addEventListener('click', (e) => e.isTrusted && pie.acciones[i]?.hacer());
        return b;
      }),
    );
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

  const CASILLAS = libre ? [] : [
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

  // ---- Lo que escribe la persona al buscar un expediente nuevo ------------------

  // Con un código equivocado la página vuelve vacía, y habría que llenarla otra
  // vez. Se recuerda solo lo del buscador, y solo mientras dura la consulta: ni
  // el código de la imagen ni los datos de identidad.
  let escrito = consulta.escrito ?? [];
  let repuestos = 0;
  const casillaDe = (nombre) => document.getElementById(nombre);

  const delBuscador = (el) =>
    el?.id && el.matches?.('input, select') && !/captcha|documento|verificacion|emision|nacimiento/i.test(el.id) &&
    !el.matches('[type=hidden], [type=button], [type=submit], [type=password], [type=date], [type=checkbox], [type=radio]') &&
    !cajaIdentidad()?.contains(el);

  if (libre) {
    document.addEventListener(
      'change',
      (e) => {
        if (!e.isTrusted || !delBuscador(e.target)) return;
        const { id: casilla, value } = e.target;
        // El último que se tocó va al final: unas listas dependen de otras.
        escrito = [...escrito.filter(([c]) => c !== casilla), ...(limpio(value) ? [[casilla, value.slice(0, 120)]] : [])].slice(-20);
        avisar('escrito', { escrito });
      },
      true,
    );
  }

  /// La página borró todo lo que la persona había escrito. Si fue ella quien
  /// vació una casilla, ya no está en la lista.
  const loBorro = () =>
    escrito.some(([c]) => casillaDe(c)) &&
    escrito.every(([c]) => !casillaDe(c) || (casillaDe(c) !== document.activeElement && !limpio(casillaDe(c).value)));

  async function reponer() {
    if (!escrito.some(([c]) => seVe(casillaDe(c)))) {
      const donde = escrito.some(([nombre]) => /^cod_/.test(nombre)) ? /por c[oó]digo de expediente/i : /por filtros/i;
      $$('a, button, [role=tab]').find((a) => donde.test(`${a.title} ${a.textContent}`))?.click();
      await dormir(400);
    }
    for (const [nombre, valor] of escrito) {
      for (let i = 0, puesto = false; i < 8 && !puesto; i++) {
        if (i) await dormir(350);
        // Algunas listas se cargan después de elegir la anterior.
        puesto = Boolean(limpio(casillaDe(nombre)?.value)) || poner(casillaDe(nombre), valor);
      }
    }
    $('#codigoCaptcha')?.focus();
  }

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
        { reloj, acciones: [{ texto: 'Recargar la página', hacer: alFormulario }] },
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
      acciones: !pedida && loEscrito() ? [{ texto: 'Consultar en cuanto se pueda', hacer: pedirConsulta }] : [],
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

  /// La tabla de las partes, una casilla por línea: lo que va desde su título
  /// hasta el apartado siguiente, esté hecha como esté hecha.
  function textoPartes() {
    const titulo = $$('h1, h2, h3, h4, h5, h6, legend, a, button, b, strong, span, p, div, td, th')
      .filter((el) => !el.closest(VENTANAS) && /^partes( procesales| del proceso)?\s*:?$/i.test(limpio(el.textContent)))
      .at(-1);
    if (!titulo) return '';
    const lineas = [];
    const paseo = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    paseo.currentNode = titulo;
    while (paseo.nextNode() && lineas.length < 400) {
      const n = paseo.currentNode;
      if (titulo.contains(n) || n.parentElement.closest(VENTANAS)) continue;
      if (n.parentElement.closest(esPanel)) break;
      const t = limpio(n.data);
      if (/^(seguimiento|notificaciones|resoluciones|escritos)\b/i.test(t)) break;
      if (t) lineas.push(t);
    }
    return lineas.join('\n').slice(0, 20000);
  }

  // ---- El botón «Descargar» de cada movimiento --------------------------------

  const BAJAR = /descarg|documentod|download/i;
  const PULSABLE = 'a, button, input[type=button], input[type=submit], input[type=image], [onclick], [role=button]';
  const NOMBRES = ['title', 'aria-label', 'alt', 'value', 'data-title', 'data-original-title', 'data-bs-original-title', 'class', 'id', 'onclick', 'href', 'src'];
  const atributos = (el) => NOMBRES.map((a) => el.getAttribute(a) ?? '').join(' ');

  /// El que la persona enseñó en este navegador: { selector, texto }.
  let aprendido = null;
  try {
    aprendido = (await chrome.storage.local.get('boton')).boton ?? null;
  } catch {
    // Sin él se busca igual.
  }

  let recuadros = [];
  /// El botón de cada recuadro, o nulo.
  let botones = [];

  /// Se ve, sin contar el propio recuadro: los de otra página de la lista están
  /// ocultos enteros, y sus botones sí valen.
  function aLaVista(el, panel) {
    let raiz = panel;
    while (raiz && !raiz.contains(el)) raiz = raiz.parentElement;
    if (getComputedStyle(el).visibility !== getComputedStyle(raiz).visibility) return false;
    for (let n = el; n && n !== raiz; n = n.parentElement) {
      const e = getComputedStyle(n);
      if (e.display === 'none' || Number(e.opacity) === 0) return false;
    }
    const caja = el.getClientRects()[0];
    return !caja || (caja.right + scrollX > 0 && caja.bottom + scrollY > 0);
  }

  /// El recuadro de un botón. Si está fuera de todos, el que comparte su caja; y
  /// si la comparten varios, el anterior, cuando [seguro].
  function recuadroDe(el, seguro) {
    for (let n = el; n; n = n.parentElement) {
      if (recuadros.includes(n)) return n;
      const dentro = recuadros.filter((p) => n.contains(p));
      if (dentro.length === 1 && (seguro || recuadros.length > 1)) return dentro[0];
      if (dentro.length) {
        return seguro ? dentro.filter((p) => p.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING).at(-1) ?? null : null;
      }
    }
    return null;
  }

  /// Dice «Descargar» en su texto, en sus atributos o en su icono.
  function suena(el) {
    const t = limpio(el.textContent);
    return (t.length < 60 && /\bdescarg(ar|ue)\b/i.test(t)) || BAJAR.test(atributos(el)) || $$('img, i, svg, span', el).some((n) => BAJAR.test(atributos(n)));
  }

  /// Busca el botón de cada recuadro, de la forma más segura a la menos. Al lado
  /// de cada uno el CEJ pone otro oculto que no lleva a ningún documento
  /// (nid=FALSO): los ocultos no se tocan, solo se cuentan.
  function buscarBotones() {
    const lista = recuadros.map(() => null);
    let ocultos = 0;
    const probar = (elementos, seguro) => {
      const dudosos = [];
      const nuevos = new Map();
      for (const el of elementos) {
        if (el.closest(VENTANAS) || /nid=falso/i.test(atributos(el))) continue;
        const panel = recuadroDe(el, seguro);
        const i = recuadros.indexOf(panel);
        if (i < 0 || lista[i] || nuevos.has(i)) continue;
        if (!aLaVista(el, panel)) {
          ocultos++;
          continue;
        }
        const p = el.closest(PULSABLE);
        const boton = p && !p.contains(panel) ? p : el;
        if (boton.ariaHidden === 'true') dudosos.push([i, boton]);
        else nuevos.set(i, boton);
      }
      for (const [i, el] of [...dudosos.reverse(), ...nuevos]) lista[i] = el;
    };
    probar($$('a.aDescarg, [href*="documentoD" i], [onclick*="documentoD" i]'), true);
    if (aprendido) probar($$(aprendido.selector).filter((el) => limpio(el.textContent) === aprendido.texto), true);
    probar($$(PULSABLE).filter(suena), false);
    probar(
      $$('img, i, svg, span, label, b, p, div').filter((el) => {
        const suyo = (n) => /^\W*descargar?\b.{0,25}$/i.test(limpio(n.textContent)) || BAJAR.test(atributos(n));
        return suyo(el) && !el.querySelector(PULSABLE) && ![...el.children].some(suyo);
      }),
      false,
    );
    return { lista, ocultos };
  }

  /// Lo que pide ese botón al CEJ: { url, cuerpo }. Nulo si no lo dice.
  function pedido(el) {
    const propia = (url) => (url && new URL(url, location.href).origin === location.origin ? new URL(url, location.href).href : null);
    // La dirección puede ir en el enlace o dentro de lo que ejecuta el botón.
    const escrita = [...el.attributes].map((a) => /[^"'()\s]*documento\w*\.html\?[^"'()\s]+/i.exec(a.value)?.[0]).find(Boolean);
    const url = propia(escrita ?? (/^https?:$/.test(el.protocol ?? '') && !/#$/.test(el.href) ? el.href : null));
    if (url) return { url };
    const f = el.form;
    if (!f || !propia(f.action) || !f.closest(esPanel)) return null;
    const cuerpo = new URLSearchParams(new FormData(f));
    if (el.name) cuerpo.append(el.name, el.value);
    if (f.method === 'post') return { url: propia(f.action), cuerpo };
    const destino = new URL(f.action);
    destino.search = cuerpo;
    return { url: destino.href };
  }

  /// Cómo están hechos los recuadros y sus botones, para corregir el complemento
  /// si el CEJ cambia. Sin textos ni números del expediente.
  function informe() {
    const palabra = (t) => (t.length <= 40 && /descarg|download|detalle|archivo|documento|\bver\b/i.test(t) ? t : t ? `(${t.length} letras)` : '');
    const direccion = (v) => v.replace(/=[^&'"\s)]+/g, '=…').replace(/(['"])(?![^'"]*\.html)[^'"]*\1/g, '$1…$1').replace(/\d{2,}/g, '…').slice(0, 120);
    const linea = (el) => {
      const partes = [el.tagName.toLowerCase()];
      if (el.id) partes.push(`#${el.id.replace(/\d+/g, 'N')}`);
      for (const c of el.classList) partes.push(`.${c}`);
      for (const a of el.attributes) {
        if (['id', 'class'].includes(a.name)) continue;
        if (['href', 'src', 'onclick', 'action'].includes(a.name)) partes.push(`[${a.name}=${direccion(a.value)}]`);
        else if (['type', 'style', 'role', 'rel', 'target', 'aria-hidden', 'data-toggle', 'disabled'].includes(a.name)) partes.push(`[${a.name}=${a.value.slice(0, 60)}]`);
        else partes.push(`[${a.name}${BAJAR.test(a.value) ? `=${palabra(a.value)}` : ''}]`);
      }
      if (getComputedStyle(el).display === 'none') partes.push(' OCULTO');
      const propio = limpio([...el.childNodes].filter((n) => n.nodeType === Node.TEXT_NODE).map((n) => n.data).join(' '));
      return `${partes.join('')} ${palabra(propio)}`.trimEnd();
    };
    const arbol = (el, nivel = 0) => (el.matches(VENTANAS) ? [] : [`${'  '.repeat(nivel)}${linea(el)}`, ...[...el.children].flatMap((h) => arbol(h, nivel + 1))]);
    const fuera = $$(PULSABLE).filter((el) => !el.closest(`${esPanel}, ${VENTANAS}`));
    const navegador = /(?:Edg|OPR|Chrome)\/\d+/.exec(navigator.userAgent)?.[0] ?? '';
    return [
      `Complemento ${chrome.runtime.getManifest().version} · ${navegador} · ventana de ${innerWidth} px`,
      `Recuadros: ${recuadros.length} · con botón: ${botones.filter(Boolean).length} · ocultos: ${buscarBotones().ocultos} · marcos: ${$$('iframe').length}`,
      ...(intentos.length ? ['--- Intentos', ...intentos] : []),
      ...recuadros.slice(0, 2).flatMap((p) => ['--- Recuadro', ...arbol(p.parentElement?.querySelectorAll(esPanel).length === 1 ? p.parentElement : p)]),
      '--- Fuera de los recuadros',
      ...fuera.map(linea),
    ]
      .join('\n')
      .slice(0, 9000);
  }

  const esDetalle = () => paneles().length > 0 || (/reporte de expediente/i.test(document.body?.innerText ?? '') && !resultados().length);

  async function enviarDetalle() {
    const movimientos = recuadros.map((p, i) => {
      const leido = pares(p);
      return { texto: /^fecha de /im.test(leido) ? leido : textoDe(p), documento: Boolean(botones[i]) };
    });
    const pagina = document.body.innerText;
    const general = pares(document, esPanel);
    const cabecera = /^expediente/im.test(general) ? general : pagina;
    const suyo = codigosEn(cabecera)[0] ?? codigosEn(pagina)[0] ?? null;
    if (libre) codigo = suyo ?? '';
    await avisar('detalle', {
      cabecera,
      movimientos,
      partes: textoPartes(),
      informe: informe(),
      codigo: suyo,
      // Solo si no se reconocen los recuadros: se lee como texto pegado.
      pagina: movimientos.length ? '' : pagina,
    });
  }

  // ---- La persona enseña cuál es el botón --------------------------------------

  let aprendiendo = false;

  function preguntarBoton() {
    aprendiendo = false;
    decir('Los movimientos ya están en Bufete. No veo ningún botón «Descargar» en esta página. ¿Tú lo ves?', {
      acciones: [
        { texto: 'Sí, mostrar cuál es', hacer: () => mostrarBoton() },
        {
          texto: 'No tiene',
          hacer: () => {
            decir('Listo. Los movimientos ya están en Bufete.');
            avisar('sin_archivos');
          },
        },
      ],
    });
  }

  function mostrarBoton(antes = '') {
    aprendiendo = true;
    decir(`${antes}Pulsa ahora el botón «Descargar» de cualquier movimiento.`, { acciones: [{ texto: 'Cancelar', hacer: preguntarBoton }] });
  }

  /// Cómo encontrar los botones iguales a este en los demás recuadros.
  function senaDe(el, panel) {
    const paso = (n) =>
      n.tagName.toLowerCase() + [...n.classList].filter((c) => !/\d{2}|^(active|focus|hover)$/.test(c)).map((c) => `.${CSS.escape(c)}`).join('');
    const pasos = [];
    for (let n = el; n && n !== panel && !n.contains(panel) && pasos.length < 3; n = n.parentElement) pasos.unshift(paso(n));
    return { selector: pasos.join(' > '), texto: limpio(el.textContent) };
  }

  // Lo que pulsa la persona sigue siempre su curso en el CEJ: aquí solo se mira.
  window.addEventListener(
    'click',
    (e) => {
      if (!e.isTrusted || !recuadros.length || pie?.caja.contains(e.target) || e.target.closest(VENTANAS)) return;
      const conocido = botones.findIndex((b) => b?.contains(e.target));
      if (conocido >= 0 && !aprendiendo) return void atender(botones[conocido], conocido);
      const pulsado = e.target.closest(PULSABLE);
      const el = pulsado && !recuadros.some((p) => pulsado.contains(p)) ? pulsado : e.target;
      // Pasar de página o abrir un detalle no es descargar.
      if (recuadros.includes(el) || el.matches('[data-toggle], [data-bs-toggle]')) return;
      const parece = suena(el);
      const indice = recuadros.indexOf(recuadroDe(el, aprendiendo && parece));
      if (indice < 0) {
        if (aprendiendo && parece) mostrarBoton('No sé de qué movimiento es ese botón. ');
      } else if (aprendiendo) ensenado(el, indice, parece);
      else if (parece) atender(el, indice);
    },
    true,
  );

  // ---- Pedir un documento ------------------------------------------------------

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

  const enPalabras = (e) =>
    ({ TimeoutError: 'el CEJ tardó demasiado', AbortError: 'el CEJ tardó demasiado', TypeError: 'el navegador no pudo leer la respuesta del CEJ' })[e?.name] ??
    String(e?.message ?? e);

  /// Qué contestó el CEJ a cada intento, para el informe. Sin direcciones.
  const intentos = [];
  const anotar = (texto) => intentos.length < 40 && intentos.push(texto);

  /// Si es un PDF, un Word o una imagen, por cómo empieza.
  async function esArchivo(blob) {
    const inicio = String.fromCharCode(...new Uint8Array(await blob.slice(0, 1024).arrayBuffer()));
    return inicio.includes('%PDF-') || /^(\xD0\xCF\x11\xE0|PK\x03\x04|\s*\{\\rtf|\xFF\xD8\xFF|\x89PNG)/.test(inicio);
  }

  function nombreEn(cabecera) {
    const largo = /filename\*\s*=\s*[\w-]*'[^']*'([^;]+)/i.exec(cabecera)?.[1];
    if (!largo) return /filename\s*=\s*"?([^";]+)/i.exec(cabecera)?.[1].trim() ?? '';
    try {
      return decodeURIComponent(largo.trim());
    } catch {
      return largo.trim();
    }
  }

  /// Dónde está el documento cuando el CEJ responde con una página que lo muestra.
  function dentroDe(html, base) {
    const el = html.querySelector('iframe[src], embed[src], object[data], frame[src]');
    const salto = html.querySelector('meta[http-equiv=refresh i]')?.content.split(/url\s*=\s*/i)[1];
    const ruta = el?.getAttribute('src') ?? el?.getAttribute('data') ?? salto?.replace(/^['"]|['"]$/g, '');
    if (!ruta) return null;
    const destino = new URL(ruta, base);
    return destino.protocol === 'data:' || /(^|\.)pj\.gob\.pe$/.test(destino.hostname) ? destino.href : null;
  }

  function loQueDice(html) {
    html.querySelectorAll('script, style, noscript').forEach((n) => n.remove());
    const dice = limpio(html.body?.textContent || html.title).slice(0, 90);
    return dice ? `en vez del archivo, el CEJ respondió «${dice}»` : 'el CEJ respondió con una página vacía';
  }

  /// La respuesta a un pedido: { estado, tipo, adjunto, url, blob }.
  async function responder({ url, cuerpo }, cache) {
    try {
      const r = await fetch(url, {
        method: cuerpo ? 'POST' : 'GET',
        body: cuerpo,
        credentials: 'include',
        cache,
        mode: cache === 'only-if-cached' ? 'same-origin' : 'cors',
        signal: AbortSignal.timeout(60000),
      });
      const cabecera = (c) => r.headers.get(c) ?? '';
      return { estado: r.status, tipo: cabecera('content-type'), adjunto: cabecera('content-disposition'), url: r.url, blob: await r.blob() };
    } catch (e) {
      if (cache !== 'only-if-cached') anotar(`pedido: ${e.name}`);
      if (e.name !== 'TypeError' || cuerpo || cache === 'only-if-cached' || !/^https?:/.test(url)) throw e;
      // Si el archivo está en otra dirección del Poder Judicial, la página no
      // puede leerlo; el complemento, sí.
      const r = await pedir({ tipo: 'bajar', id, url });
      if (!r?.estado) throw e;
      const bytes = Uint8Array.from(atob(r.datos), (c) => c.charCodeAt(0));
      return { ...r, blob: new Blob([bytes], { type: r.tipo }) };
    }
  }

  async function bajar(que, { saltos = 2, cache = 'default' } = {}) {
    const { estado, tipo, adjunto, url, blob } = await responder(que, cache);
    const conNombre = /attachment|filename/i.test(adjunto);
    anotar(`pedido: ${estado} ${tipo.split(';')[0] || 'sin tipo'}${conNombre ? ', adjunto' : ''}, ${blob.size} bytes`);
    if (!conNombre) contestaPagina = true;
    if (estado === 403 || estado === 429) throw Object.assign(definitivo(`el CEJ no dejó descargarlo (${estado})`), { vetado: true });
    if (estado < 200 || estado > 299) throw new Error(`el CEJ respondió ${estado}`);
    // Manda lo que trae, no la etiqueta: un PDF puede venir marcado como página.
    if (!conNombre && !(await esArchivo(blob))) {
      const texto = await blob.text();
      if (/text\/html/i.test(tipo) || /^\s*<(!doctype|html|head|body|script|meta)/i.test(texto)) {
        const html = new DOMParser().parseFromString(texto, 'text/html');
        const destino = saltos && dentroDe(html, url);
        if (destino) return bajar({ url: destino }, { saltos: saltos - 1, cache });
        throw new Error(loQueDice(html));
      }
    }
    if (!blob.size) throw new Error('el archivo está vacío');
    if (blob.size > MAXIMO) throw definitivo('el archivo pesa más de 25 MB');
    return { blob, nombre: nombreEn(adjunto) };
  }

  /// Un fallo suelto suele ser pasajero: se pide una vez más.
  async function traer(que) {
    try {
      return await bajar(que);
    } catch (e) {
      if (e.definitivo) throw e;
      await dormir(2500);
      return bajar(que);
    }
  }

  // ---- La descarga normal del navegador ----------------------------------------

  /// El CEJ entrega el archivo a un pedido directo. Nulo mientras no se sabe.
  let directo = null;
  /// Alguna vez contestó con una página en lugar de un adjunto.
  let contestaPagina = false;
  /// Ni pulsando el botón desde aquí llega nada: tiene que pulsarlo la persona.
  let soloPersona = false;

  const enlaceDe = (el) => el.form ?? (/^https?:$/.test(el.protocol ?? '') && !/#$/.test(el.href) ? el : null);

  /// Carpeta y nombre, sin extensión, con los que queda en la computadora.
  function nombreDe(indice) {
    const leido = pares(recuadros[indice]);
    const dato = (e) => new RegExp(`^${e}[^\\t]*\\t(.+)$`, 'im').exec(leido)?.[1] ?? '';
    const fecha = /(\d{2})\/(\d{2})\/(\d{4})/.exec(dato('fecha de'));
    const nombre = [String(indice + 1).padStart(2, '0'), fecha && `${fecha[3]}-${fecha[2]}-${fecha[1]}`, dato('acto')].filter(Boolean).join(' ');
    const simple = nombre.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^\w -]+/g, ' ');
    return `Bufete CEJ/${codigo || 'Expediente'}/${limpio(simple).slice(0, 80).trim()}`;
  }

  /// Pulsa un botón de la página. Si el CEJ contesta con otra página, va a un
  /// marco aparte y esta no se pierde.
  let marco;
  function pulsar(el) {
    marco?.remove();
    marco = document.createElement('iframe');
    marco.name = 'bufete-descargas';
    marco.hidden = true;
    document.body.append(marco);
    const destino = enlaceDe(el);
    const antes = destino?.target;
    if (destino) destino.target = marco.name;
    el.click();
    if (destino) destino.target = antes;
  }

  const vigilar = (indice, esperada, ms) => pedir({ tipo: 'vigilar', id, indice, esperada, ms, nombre: nombreDe(indice) });
  const vigilado = (indice, ms, soloDescarga) => pedir({ tipo: 'vigilado', id, indice, ms, soloDescarga });

  /// Lo que dejó una pulsación: el archivo o, si no se puede leer, el nombre con
  /// el que quedó en la computadora.
  async function recoger(r) {
    anotar(`navegador: ${r?.descarga === undefined ? (r ? 'otra página' : 'nada') : r.fallo ?? 'descargado'}`);
    if (!r) throw new Error('al pulsar «Descargar» no llegó ningún archivo; mira si el navegador pide permiso');
    if (r.fallo) throw new Error(r.fallo);
    const soltar = () => pedir({ tipo: 'soltar', id, descarga: r.descarga, pestana: r.pestana });
    try {
      // El navegador suele guardar un momento lo que acaba de bajar.
      return { ...(await bajar({ url: r.url }, { cache: 'only-if-cached' })), soltar };
    } catch {
      // No lo guardó: se le pide al CEJ, salvo que ya se haya negado.
    }
    let motivo;
    if (directo !== false) {
      try {
        const archivo = await bajar({ url: r.url }, { cache: 'no-store' });
        directo = true;
        return { ...archivo, soltar };
      } catch (e) {
        directo ||= false;
        motivo = e;
      }
    }
    if (r.nombre) return { disco: r.nombre };
    throw motivo ?? new Error('el CEJ abrió otra página en vez del archivo');
  }

  async function porNavegador(el, indice, esperada) {
    await vigilar(indice, esperada, 30000);
    pulsar(el);
    let pagina;
    marco.addEventListener('load', async () => {
      try {
        if (marco.contentWindow.location.href === 'about:blank') return;
        pagina = new Error(loQueDice(marco.contentDocument.cloneNode(true)));
      } catch {
        pagina = new Error('el CEJ abrió una página en vez del archivo');
      }
      contestaPagina = true;
      // Esa página puede ser una espera que acaba en el archivo.
      await dormir(5000);
      pedir({ tipo: 'rendirse', id, indice });
    });
    const r = await vigilado(indice, 30000);
    if (!r && pagina) {
      anotar('navegador: otra página');
      throw pagina;
    }
    return recoger(r);
  }

  const botonDe = (indice) => (botones[indice]?.isConnected ? botones[indice] : buscarBotones().lista[indice]);

  /// Lo que ya bajó la persona al enseñar el botón.
  const listos = new Map();

  async function obtener(indice, pulsando) {
    const listo = listos.get(indice);
    listos.delete(indice);
    if (listo) return listo;
    const el = botonDe(indice);
    if (!el) throw new Error('el botón ya no está');
    if (el.disabled) throw definitivo('su botón «Descargar» está apagado en el CEJ');
    const que = pedido(el);
    let motivo;
    if (que && directo !== false && !pulsando) {
      try {
        const archivo = await traer(que);
        directo = true;
        return archivo;
      } catch (e) {
        // Si el CEJ se niega, no se busca otra vía: le toca a la persona.
        if (e.definitivo) throw e;
        motivo = e;
      }
    }
    if (soloPersona && !pulsando) throw motivo ?? new Error('el CEJ no lo entrega solo');
    try {
      return await porNavegador(el, indice, que?.url);
    } catch (e) {
      soloPersona = true;
      throw motivo ?? e;
    }
  }

  // ---- Llevar los archivos a Bufete ----------------------------------------------

  /// Los que faltan en Bufete, y los que quedaron en la computadora.
  const porBajar = new Set();
  const enDisco = new Set();
  const acuses = new Map();

  /// Pasa el archivo a la aplicación y espera a que lo guarde. Devuelve lo que
  /// contesta, o nulo si ya no hay nadie esperando.
  async function entregar(indice, archivo) {
    const acuse = new Promise((bien) => acuses.set(indice, bien));
    const datos = archivo.disco ? { disco: archivo.disco } : { datos: await aBase64(archivo.blob), nombre: archivo.nombre };
    await avisar('documento', { indice, ...datos });
    const r = await Promise.race([acuse, dormir(15000)]);
    acuses.delete(indice);
    if (aprendido) chrome.storage.local.set({ boton: aprendido }).catch(() => {});
    marcar(indice, false);
    porBajar.delete(indice);
    if (archivo.disco) enDisco.add(indice);
    else enDisco.delete(indice);
    return r ?? null;
  }

  function marcar(indice, si) {
    const el = botonDe(indice);
    if (!el) return;
    if (si) el.style.setProperty('outline', '3px solid #E0A100', 'important');
    else el.style.removeProperty('outline');
    if (si) el.style.setProperty('outline-offset', '2px');
    else el.style.removeProperty('outline-offset');
  }

  const archivos = (n) => (n === 1 ? '1 archivo' : `${n} archivos`);

  /// Cómo quedó todo y qué le toca a la persona.
  function resumir(motivo = '', antes = '') {
    const quedan = [...porBajar];
    const disco = enDisco.size
      ? `${archivos(enDisco.size)} en tu carpeta Descargas › Bufete CEJ: en Bufete pulsa «Elegir los archivos» y cada uno irá a su actuado. `
      : '';
    if (!quedan.length) return decir(antes + (disco || 'Listo. Los movimientos ya están en Bufete.'));
    for (const i of quedan) marcar(i, true);
    const cuantos = quedan.length === 1 ? 'Falta 1 archivo' : `Faltan ${quedan.length} archivos`;
    decir(
      `${antes}${disco}${cuantos}${motivo ? `: ${motivo}` : ''}. Pulsa tú «Descargar» en ${quedan.length === 1 ? 'el movimiento marcado' : 'los movimientos marcados'} en amarillo y Bufete lo pondrá en su actuado.`,
      { acciones: quedan.length > 1 ? [{ texto: 'Descargar todos seguidos', hacer: () => descargar(quedan, true) }] : [] },
    );
  }

  let descargando = false;
  let parar = false;

  /// [pulsando], sin pedidos directos: se pulsa cada botón, uno tras otro, porque
  /// así lo pidió la persona.
  async function descargar(indices, pulsando = false) {
    if (descargando) return;
    if (!indices.length) return resumir();
    descargando = true;
    parar = false;
    for (const i of indices) porBajar.add(i);
    let seguidos = 0;
    let motivo = '';
    for (const [n, indice] of indices.entries()) {
      if (n) await dormir(1000);
      // Con dos rechazos seguidos no se insiste.
      if (parar || seguidos > 1) break;
      // La persona pudo bajarlo mientras tanto.
      if (!porBajar.has(indice)) continue;
      const permiso = pulsando || directo === false ? ' Si el navegador pregunta, permite varias descargas.' : ' No cierres esta ventana.';
      decir(`Trayendo el archivo ${n + 1} de ${indices.length}…${permiso}`);
      try {
        const archivo = await obtener(indice, pulsando);
        const r = await entregar(indice, archivo);
        // Ya está en su actuado: la copia de la computadora sobra.
        if (r?.ok) await archivo.soltar?.();
        seguidos = 0;
        motivo = '';
      } catch (e) {
        seguidos++;
        motivo = enPalabras(e);
        await avisar('documento', { indice, error: motivo });
      }
    }
    descargando = false;
    resumir(motivo);
    await avisar('documentos_fin', { informe: informe() });
  }

  /// La persona pulsó «Descargar»: el CEJ hace lo suyo y aquí se espera el
  /// archivo. Nulo si no llegó nada.
  async function observar(el, indice, ms) {
    const destino = enlaceDe(el);
    // Si el CEJ contesta con una página, que sea en otra pestaña: esta se
    // perdería, con lo que falta por bajar.
    if (destino && contestaPagina && !destino.target) {
      destino.target = '_blank';
      setTimeout(() => destino.removeAttribute('target'));
    }
    // La página pudo cambiar la dirección en el mismo clic.
    await new Promise((bien) => setTimeout(bien));
    await vigilar(indice, pedido(el)?.url, ms);
    let r = await vigilado(indice, ms);
    if (!r || r.descarga !== undefined) return r && recoger(r);
    try {
      return await recoger(r);
    } catch {
      decir('El CEJ abrió otra pestaña. Si pide algo, complétalo ahí; si muestra el documento, guárdalo con su botón de descargar. Bufete lo reconocerá.');
      r = await vigilado(indice, ms, true);
      return r && recoger(r);
    }
  }

  const enCurso = new Set();
  let reanudado = false;
  async function atender(el, indice) {
    if (enCurso.has(indice)) return;
    enCurso.add(indice);
    decir('Descargando… Espera a que el CEJ entregue el archivo.');
    let antes;
    try {
      const archivo = await observar(el, indice, 120000);
      if (!archivo) throw new Error('no llegó ningún archivo; mira si el navegador pide permiso');
      const r = await entregar(indice, archivo);
      antes = archivo.disco
        ? ''
        : r?.ok
          ? r.ya
            ? 'Ese archivo ya estaba en su actuado. '
            : 'Archivo guardado en su actuado. '
          : r?.error
            ? `Se descargó, pero Bufete no pudo guardarlo: ${r.error}. `
            : 'Se descargó a tu computadora. Bufete ya no lo esperaba: súbelo con «Adjuntar» en su actuado. ';
    } catch (e) {
      antes = `No llegó: ${enPalabras(e)}. `;
    }
    enCurso.delete(indice);
    if (descargando || enCurso.size) return;
    resumir('', antes);
    // Si la persona acaba de pasar una verificación, quizá el CEJ ya entregue los
    // demás: se prueba con uno, una sola vez.
    if (!directo && !reanudado && porBajar.size) {
      reanudado = true;
      const [otro] = porBajar;
      const que = pedido(botonDe(otro));
      try {
        if (que) listos.set(otro, await bajar(que));
        directo = Boolean(que);
      } catch {
        directo = false;
      }
    }
    if (directo && porBajar.size && !enCurso.size) descargar([...porBajar]);
  }

  async function ensenado(el, indice, parece) {
    if (enCurso.has(indice)) return;
    enCurso.add(indice);
    decir('Un momento: mirando qué entrega ese botón…');
    let archivo = null;
    let motivo = '';
    try {
      archivo = await observar(el, indice, parece ? 60000 : 15000);
    } catch (e) {
      motivo = enPalabras(e);
    }
    enCurso.delete(indice);
    if (!aprendiendo) return;
    if (!archivo && !motivo && !parece) return mostrarBoton('Al pulsar ahí no se descargó nada. ');
    aprendiendo = false;
    aprendido = senaDe(el, recuadros[indice]);
    botones = buscarBotones().lista;
    botones[indice] = el;
    // Lo que bajó la persona se queda también en su computadora.
    if (archivo) listos.set(indice, { ...archivo, soltar: null });
    decir('Entendido. Trayendo los archivos…');
    // Primero el que pulsó la persona.
    avisar('botones', { indices: [indice, ...botones.keys()].filter((k, n) => botones[k] && (n === 0 || k !== indice)) });
  }

  chrome.runtime.onMessage.addListener((m) => {
    if (m?.id !== id) return;
    if (m.tipo === 'documentos') descargar(m.indices);
    if (m.tipo === 'guardado') acuses.get(m.indice)?.(m);
    if (m.tipo === 'parar') parar = true;
    if (m.tipo === 'preguntar_boton') {
      // A lo ancho, para que se vea lo mismo que en una pestaña normal.
      pedir({ tipo: 'ancho', id });
      preguntarBoton();
    }
    if (m.tipo === 'identidad') ponerIdentidad(m.datos);
  });

  // ---- Bucle: qué página hay delante -----------------------------------------

  let rellenos = 0;
  let faltan = [];
  let parte = consulta.parte;
  let abierto = 0;
  let quieto = '';
  let esperas = 0;

  async function mirar() {
    if (esDetalle()) {
      // La página puede seguir pintando recuadros y botones: se espera a que no cambie.
      recuadros = paneles();
      let busqueda = buscarBotones();
      const hay = () => busqueda.lista.some(Boolean);
      const visto = `${document.readyState}|${recuadros.length}|${busqueda.lista.filter(Boolean).length}`;
      const cambio = visto !== quieto;
      quieto = visto;
      if (document.readyState !== 'complete' || cambio || (recuadros.length && !hay() && esperas++ < 5)) {
        fase('leyendo', 'Leyendo el expediente…');
        return true;
      }
      // El CEJ esconde partes de la página en las ventanas estrechas.
      const ensanchar = !hay() && busqueda.ocultos > 0;
      if (ensanchar) {
        await pedir({ tipo: 'ancho', id });
        await dormir(700);
        busqueda = buscarBotones();
      }
      botones = busqueda.lista;
      await enviarDetalle();
      if (ensanchar && hay()) await pedir({ tipo: 'ancho', id, volver: true });
      decir(
        libre
          ? 'Expediente leído. En Bufete, elige quién es tu cliente y pulsa «Guardar expediente». No cierres esta ventana si quieres sus archivos.'
          : 'Expediente leído. Pasando los movimientos a Bufete…',
      );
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
      const mio = lista.find((r) => codigo && r.codigo === codigo) ?? (lista.length === 1 && (libre || !lista[0].codigo) ? lista[0] : null);
      if (!mio && libre) {
        fase('elegir', 'Abre en la lista el expediente que quieres agregar a Bufete.');
      } else if (!mio) {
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
      if (libre) {
        if (repuestos < 6 && loBorro()) {
          repuestos++;
          await reponer();
        }
      } else if (rellenos < 6 && ((!rellenos && casilla.value !== numero.expediente) || seVacio())) {
        rellenos++;
        faltan = await rellenar();
      }
      const casillaParte = $('#parte');
      if (parte && !libre && casillaParte !== document.activeElement && !limpio(casillaParte?.value)) poner(casillaParte, parte);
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
        fase('sin_resultados', `Sin resultados. Revisa ${libre ? 'el número y ' : ''}la casilla «Parte» (los dos apellidos o la razón social) ${luego}`);
      } else if (libre) {
        fase('captcha', 'Busca el expediente: pon su número o los filtros, la parte y el código de la imagen, y pulsa «Consultar». Bufete lo guardará con todo.');
      } else if (faltan.length) {
        fase('captcha', `Completa ${faltan.join(', ')}, escribe el código de la imagen y pulsa «Consultar».`, faltan.join(', '));
      } else {
        fase('captcha', 'Escribe el código de la imagen y pulsa «Consultar». Lo demás se hace solo.');
      }
      return true;
    }

    if (sinResultados) {
      fase('sin_resultados', 'Sin resultados. Vuelve al formulario, revisa la casilla «Parte» y consulta otra vez.', undefined, {
        acciones: [{ texto: 'Volver al formulario', hacer: alFormulario }],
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
