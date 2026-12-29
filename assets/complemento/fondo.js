// Abre la miniventana del CEJ y lleva los mensajes entre esa ventana y la
// pestaña de Bufete. Solo hay una consulta a la vez.
'use strict';

const CEJ = 'https://cej.pj.gob.pe/cej/forms/busquedaform.html';
const ANCHO = 660;
const ALTO = 780;
// Con este ancho el CEJ se ve como en una pestaña normal.
const ANCHO_COMPLETO = 1240;

const FORMATO = {
  expediente: /^\d{5}$/,
  anio: /^\d{4}$/,
  incidente: /^\d{1,3}$/,
  distrito: /^\d{4}$/,
  organo: /^[A-Z]{2}$/,
  especialidad: /^[A-Z]{2}$/,
  juzgado: /^\d{2}$/,
};

// El navegador apaga este guion cuando no hay mensajes: el estado se guarda.
const leer = async () => (await chrome.storage.session.get('consulta')).consulta ?? null;
const guardar = (consulta) => chrome.storage.session.set({ consulta });

// Los mensajes se atienden de uno en uno, para que dos no pisen el estado.
let cola = Promise.resolve();
const enSerie = (f) => {
  const r = cola.then(f);
  cola = r.catch(() => {});
  return r;
};

const aLaApp = (c, mensaje) =>
  chrome.tabs.sendMessage(c.app, { para: 'app', mensaje: { ...mensaje, id: c.id } }).catch(() => {});

const existe = async (tab) => {
  try {
    return Boolean(await chrome.tabs.get(tab));
  } catch {
    return false;
  }
};

async function cerrar() {
  const c = await leer();
  await chrome.storage.session.remove('consulta');
  for (const tab of c?.pestanas ?? []) await chrome.tabs.remove(tab).catch(() => {});
}

/// Al costado derecho de la ventana de Bufete.
async function sitio(ventanaApp) {
  try {
    const v = await chrome.windows.get(ventanaApp);
    const alto = Math.min(ALTO, Math.max(520, v.height - 60));
    return { width: ANCHO, height: alto, left: Math.max(0, v.left + v.width - ANCHO - 12), top: Math.max(0, v.top + 40) };
  } catch {
    return { width: ANCHO, height: ALTO };
  }
}

async function consultar(m, remitente) {
  // Libre: la persona busca el expediente que quiere agregar y llena todo ella.
  const numero = m.libre === true ? null : {};
  for (const [campo, formato] of numero ? Object.entries(FORMATO) : []) {
    const v = String(m.numero?.[campo] ?? '');
    if (!formato.test(v)) return { error: `El número de expediente no es válido (${campo}).` };
    numero[campo] = v;
  }
  vigilias.clear();
  const c = {
    id: String(m.id),
    app: remitente.tab.id,
    numero,
    parte: String(m.parte ?? '').slice(0, 80),
    pestanas: [],
  };
  const previa = await leer();
  const abierta = previa?.app === c.app ? previa.pestanas[0] : undefined;
  if (abierta !== undefined && (await existe(abierta))) {
    // Se sigue en la misma ventana: al actualizar varios no se abre una por cada uno.
    c.pestanas = previa.pestanas;
    await guardar(c);
    const tab = await chrome.tabs.update(abierta, { url: CEJ, active: true });
    await chrome.windows.update(tab.windowId, { focused: true });
    return { ok: true };
  }
  if (previa) await cerrar();
  const posicion = await sitio(remitente.tab.windowId);
  let ventana;
  try {
    ventana = await chrome.windows.create({ url: CEJ, type: 'popup', focused: true, ...posicion });
  } catch {
    // El navegador rechaza una posición fuera de la pantalla.
    ventana = await chrome.windows.create({ url: CEJ, type: 'popup', focused: true, width: ANCHO, height: ALTO });
  }
  c.pestanas = [ventana.tabs[0].id];
  await guardar(c);
  return { ok: true };
}

/// Ensancha la ventana del CEJ, hacia la izquierda, o la deja como estaba.
async function ensanchar(c, ventana, volver) {
  const { id, left, width } = await chrome.windows.get(ventana);
  if (volver) {
    if (c.antes) await chrome.windows.update(id, c.antes);
  } else if (width < ANCHO_COMPLETO) {
    await guardar({ ...c, antes: { left, width } });
    await chrome.windows.update(id, { left: Math.max(0, left + width - ANCHO_COMPLETO), width: ANCHO_COMPLETO });
  }
  return { ok: true };
}

// ---- Lo que baja el navegador al pulsar «Descargar» ---------------------------

const plazo = (ms) => new Promise((r) => setTimeout(r, ms));
/// Lo mismo, sin que el navegador apague este guion mientras tanto.
async function espera(ms) {
  for (let queda = ms; queda > 0; queda -= 20000) {
    await plazo(Math.min(queda, 20000));
    await chrome.runtime.getPlatformInfo();
  }
}
const DEL_PJ = /^(blob:)?https?:\/\/([\w-]+\.)*pj\.gob\.pe(:\d+)?\//;
const delPj = (d) => [d.finalUrl, d.url, d.referrer].some((u) => DEL_PJ.test(u ?? ''));

/// Una por cada botón pulsado, por la posición de su recuadro: la dirección que
/// se espera, el nombre para el archivo y lo que se ve llegar.
const vigilias = new Map();

function vigilar({ indice, nombre, esperada, ms }) {
  const v = { nombre, esperada, hasta: Date.now() + ms };
  v.algo = new Promise((bien) => (v.avisar = bien));
  v.baja = new Promise((bien) => (v.bajando = bien));
  vigilias.set(indice, v);
  return { ok: true };
}

/// De qué botón es lo que llega de [direcciones]: del que esperaba una de ellas
/// o de uno que no sabía cuál. [aSolas], del único que espera algo.
function vigiliaDe(direcciones, aSolas) {
  const libres = [...vigilias.values()].filter((v) => v.descarga === undefined && v.hasta > Date.now());
  const justa = libres.find((v) => v.esperada && direcciones.includes(v.esperada));
  if (justa) return justa;
  return libres.length === 1 && (aSolas || !libres[0].esperada) ? libres[0] : null;
}

const descargas = new Map();
/// De qué botón es la descarga [d], o nulo si no la pidió ninguno.
function duenaDe(d) {
  if (!descargas.has(d.id)) {
    const buscar = async () => {
      if (!delPj(d) || !(await leer())) return null;
      const direcciones = [d.url, d.finalUrl];
      for (let i = 0; i < 15; i++) {
        const v = vigiliaDe(direcciones, i === 14);
        if (v) {
          v.descarga = d.id;
          v.url = d.finalUrl || d.url;
          v.avisar();
          v.bajando();
          return v;
        }
        // El aviso de la página puede llegar un poco después que la descarga.
        await plazo(100);
      }
      return null;
    };
    descargas.set(d.id, buscar());
  }
  return descargas.get(d.id);
}
chrome.downloads.onCreated.addListener((d) => void duenaDe(d));

const TIPOS = { 'application/msword': 'doc', 'application/rtf': 'rtf', 'text/rtf': 'rtf', 'image/jpeg': 'jpg', 'image/png': 'png' };
function extension(d) {
  const suya = /\.(pdf|docx?|rtf|odt|xlsx?|jpe?g|png|zip)$/i.exec(d.filename)?.[1];
  return suya?.toLowerCase() ?? TIPOS[d.mime] ?? 'pdf';
}
// Con su nombre en una carpeta propia, luego se sabe de qué actuado es cada uno.
chrome.downloads.onDeterminingFilename.addListener((d, sugerir) => {
  if (!delPj(d)) return;
  duenaDe(d).then(
    (v) => (v ? sugerir({ filename: `${v.nombre}.${extension(d)}`, conflictAction: 'uniquify' }) : sugerir()),
    () => sugerir(),
  );
  return true;
});

/// Una pestaña que abrió un botón: puede ser el archivo, que entonces empieza a
/// bajar, o una página.
function verPestana(id, url) {
  if (!vigilias.size || !DEL_PJ.test(url ?? '')) return;
  const v = vigiliaDe([url], true);
  if (!v) return;
  v.url = url;
  v.pestana = id;
  v.avisar();
}
chrome.tabs.onUpdated.addListener(async (id, cambio) => {
  if (cambio.url && vigilias.size && !(await leer())?.pestanas.includes(id)) verPestana(id, cambio.url);
});

/// Espera a que la descarga termine: { nombre } o { fallo }.
async function terminada(id) {
  for (let i = 0; i < 240; i++) {
    const [d] = await chrome.downloads.search({ id });
    if (!d) return { fallo: 'la descarga se canceló' };
    if (d.state === 'complete') return d.fileSize === 0 ? { fallo: 'el archivo está vacío' } : { nombre: d.filename.split(/[\\/]/).at(-1) };
    if (d.state === 'interrupted') return { fallo: /^USER/.test(d.error) ? 'la descarga se canceló' : `el navegador no pudo descargarlo (${d.error})` };
    await plazo(500);
  }
  return { fallo: 'la descarga sigue sin terminar en el navegador' };
}

/// Qué llegó tras pulsar el botón [indice]: { url, descarga, nombre } o
/// { url, pestana }. Nulo si en [ms] no llegó nada.
async function vigilado({ indice, ms, soloDescarga }, remitente) {
  const v = vigilias.get(indice);
  if (!v) return null;
  v.hasta = Date.now() + ms;
  await Promise.race([soloDescarga ? v.baja : v.algo, espera(ms)]);
  if (v.descarga === undefined && v.pestana !== undefined && !soloDescarga) await Promise.race([v.baja, plazo(2500)]);
  const olvidar = () => vigilias.get(indice) === v && vigilias.delete(indice);
  if (v.descarga === undefined) {
    if (v.pestana !== undefined && !soloDescarga) return { url: v.url, pestana: v.pestana };
    olvidar();
    return null;
  }
  const fin = await terminada(v.descarga);
  // La pestaña que se abrió para bajarlo pudo tapar esta ventana.
  if (v.pestana !== undefined) await chrome.windows.update(remitente.tab.windowId, { focused: true }).catch(() => {});
  olvidar();
  return { url: v.url, descarga: v.descarga, pestana: v.pestana, ...fin };
}

/// El archivo ya está en Bufete: sobran la copia y la pestaña que lo trajo.
async function soltar({ descarga, pestana }) {
  if (descarga !== undefined) {
    await chrome.downloads.removeFile(descarga).catch(() => {});
    await chrome.downloads.erase({ id: descarga }).catch(() => {});
  }
  if (pestana !== undefined) await chrome.tabs.remove(pestana).catch(() => {});
  return { ok: true };
}

/// Pide un documento que está en otra dirección del Poder Judicial.
async function bajar({ url }) {
  if (!/^https?:/.test(url) || !DEL_PJ.test(url)) return null;
  const r = await fetch(url, { credentials: 'include', signal: AbortSignal.timeout(60000) });
  const bytes = new Uint8Array(await r.arrayBuffer());
  let texto = '';
  for (let i = 0; i < bytes.length; i += 32768) texto += String.fromCharCode(...bytes.subarray(i, i + 32768));
  const cabecera = (c) => r.headers.get(c) ?? '';
  return { estado: r.status, tipo: cabecera('content-type'), adjunto: cabecera('content-disposition'), url: r.url, datos: btoa(texto) };
}

/// Lo que puede tardar se atiende aparte, sin parar los demás mensajes.
const APARTE = {
  espera: ({ ms }) => plazo(Math.min(Number(ms) || 0, 5000)).then(() => ({ ok: true })),
  vigilar,
  vigilado,
  rendirse: ({ indice }) => (vigilias.get(indice)?.avisar(), { ok: true }),
  soltar,
  bajar,
};

async function deLaApp(m, remitente) {
  const c = await leer();
  switch (m.tipo) {
    case 'consultar':
      return consultar(m, remitente);
    case 'extensiones':
      // Una página web no puede abrir esta dirección; el complemento, sí.
      await chrome.tabs.create({ url: 'chrome://extensions' });
      return { ok: true };
    case 'inicio':
    case 'cerrar':
      if (c?.app === remitente.tab.id) await cerrar();
      return { ok: true };
    case 'mostrar':
      if (c?.app === remitente.tab.id) {
        const tab = await chrome.tabs.update(c.pestanas.at(-1), { active: true });
        await chrome.windows.update(tab.windowId, { focused: true });
      }
      return { ok: true };
    case 'identidad':
      // Pasa a la ventana del CEJ que la pidió. El complemento no la guarda.
      if (c?.id === m.id && c.lector !== undefined) {
        await chrome.tabs.sendMessage(c.lector, { tipo: 'identidad', id: c.id, datos: m.datos }).catch(() => {});
      }
      return { ok: true };
    case 'documentos':
      if (!c || c.id !== m.id) return { error: 'La consulta ya no está abierta.' };
      await chrome.tabs.sendMessage(c.lector, { tipo: 'documentos', id: c.id, indices: m.indices });
      return { ok: true };
    case 'parar':
    case 'preguntar_boton':
    case 'guardado': {
      // Lo que quedaba por descargar ya no se espera, hay que preguntar a la
      // persona cuál es el botón, o un archivo ya se guardó.
      const { canal: _, de: __, ...mensaje } = m;
      if (c?.id === m.id) await chrome.tabs.sendMessage(c.lector, mensaje).catch(() => {});
      return { ok: true };
    }
    default:
      return { error: 'Mensaje desconocido.' };
  }
}

async function delCej(m, remitente) {
  const c = await leer();
  // Una pestaña del CEJ que la persona abrió por su cuenta no se toca.
  if (!c || !c.pestanas.includes(remitente.tab.id)) return null;
  if (m.tipo === 'inicio') return { id: c.id, numero: c.numero, parte: c.parte, escrito: c.escrito };
  if (m.id !== c.id) return null;
  if (m.tipo === 'ancho') return ensanchar(c, remitente.tab.windowId, m.volver);
  if (m.tipo === 'escrito') {
    // Lo que la persona puso en el buscador, por si la página vuelve vacía.
    await guardar({ ...c, escrito: m.escrito });
    return { ok: true };
  }
  if (m.tipo === 'parte') {
    await guardar({ ...c, parte: m.parte });
    return { ok: true };
  }
  if (m.tipo === 'detalle' || m.fase === 'identidad') await guardar({ ...c, lector: remitente.tab.id, leido: m.tipo === 'detalle' });
  const { de: _, ...mensaje } = m;
  await aLaApp(c, m.tipo === 'detalle' ? { ...mensaje, parte: c.parte } : mensaje);
  return { ok: true };
}

chrome.runtime.onMessage.addListener((m, remitente, responder) => {
  if (!remitente.tab || (m?.de !== 'app' && m?.de !== 'cej')) return false;
  if (m.de === 'cej' && Object.hasOwn(APARTE, m.tipo)) {
    (async () => {
      if (!(await leer())?.pestanas.includes(remitente.tab.id)) return null;
      return APARTE[m.tipo](m, remitente);
    })().then(responder, () => responder(null));
    return true;
  }
  enSerie(() => (m.de === 'app' ? deLaApp(m, remitente) : delCej(m, remitente))).then(
    responder,
    (e) => responder({ error: String(e?.message ?? e) }),
  );
  return true;
});

// El CEJ puede abrir el detalle en otra pestaña: también es de la consulta.
chrome.tabs.onCreated.addListener((tab) => {
  verPestana(tab.id, tab.pendingUrl || tab.url);
  enSerie(async () => {
    const c = await leer();
    // Con el detalle ya leído, las que se abran son de sus documentos.
    if (c && !c.leido && c.pestanas.includes(tab.openerTabId)) await guardar({ ...c, pestanas: [...c.pestanas, tab.id] });
  });
});

chrome.tabs.onRemoved.addListener((id) =>
  enSerie(async () => {
    const c = await leer();
    if (!c) return;
    if (id === c.app) return cerrar();
    if (!c.pestanas.includes(id)) return;
    const pestanas = c.pestanas.filter((p) => p !== id);
    if (pestanas.length) return guardar({ ...c, pestanas });
    await chrome.storage.session.remove('consulta');
    await aLaApp(c, { tipo: 'cerrada' });
  }),
);

// Recién instalado, se une a las pestañas de Bufete ya abiertas: no hace falta recargarlas.
chrome.runtime.onInstalled.addListener(async () => {
  const { matches } = chrome.runtime.getManifest().content_scripts.find((g) => g.js.includes('puente.js'));
  for (const tab of await chrome.tabs.query({ url: matches })) {
    chrome.scripting.executeScript({ target: { tabId: tab.id }, files: ['puente.js'] }).catch(() => {});
  }
});

// El icono lleva a la aplicación.
chrome.action.onClicked.addListener(() => {
  const { matches } = chrome.runtime.getManifest().content_scripts.find((g) => g.js.includes('puente.js'));
  chrome.tabs.create({ url: matches[0].replace(/\*$/, 'cej') });
});
