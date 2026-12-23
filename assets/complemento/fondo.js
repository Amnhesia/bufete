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
  const numero = {};
  for (const [campo, formato] of Object.entries(FORMATO)) {
    const v = String(m.numero?.[campo] ?? '');
    if (!formato.test(v)) return { error: `El número de expediente no es válido (${campo}).` };
    numero[campo] = v;
  }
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

// ---- Qué baja un botón que no dice adónde lleva -----------------------------

// Solo mientras el complemento pulsa uno: { url, hecho, avisar }.
let vigilia = null;
const delSitio = (url) => /^(blob:)?https:\/\/cej\.pj\.gob\.pe\//.test(url ?? '');

function vigilar() {
  const v = { url: null };
  v.hecho = new Promise((bien) => {
    v.avisar = (url) => {
      v.url ??= url;
      bien();
    };
  });
  vigilia = v;
  return { ok: true };
}

async function vigilado() {
  const v = vigilia;
  await Promise.race([v?.hecho, new Promise((r) => setTimeout(r, 8000))]);
  if (vigilia === v) vigilia = null;
  return { url: v?.url ?? null };
}

chrome.downloads.onCreated.addListener((d) => {
  const url = d.finalUrl || d.url;
  if (!vigilia || !delSitio(url)) return;
  vigilia.avisar(url);
  // El archivo lo pide el complemento para guardarlo en su actuado: no hace
  // falta que quede también en la carpeta de descargas.
  chrome.downloads.cancel(d.id).then(() => chrome.downloads.erase({ id: d.id })).catch(() => {});
});

/// Una pestaña que abrió ese botón: interesa su dirección y se cierra.
function esDeLaVigilia(tab, url) {
  if (!vigilia || !delSitio(url)) return false;
  vigilia.avisar(url);
  chrome.tabs.remove(tab).catch(() => {});
  return true;
}
chrome.tabs.onUpdated.addListener((id, cambio) => {
  if (vigilia?.pestana === id) esDeLaVigilia(id, cambio.url);
});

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
      // Lo que quedaba por descargar ya no se espera, o hay que preguntar a la
      // persona cuál es el botón. La ventana sigue abierta.
      if (c?.id === m.id) await chrome.tabs.sendMessage(c.lector, { tipo: m.tipo, id: c.id }).catch(() => {});
      return { ok: true };
    default:
      return { error: 'Mensaje desconocido.' };
  }
}

async function delCej(m, remitente) {
  const c = await leer();
  // Una pestaña del CEJ que la persona abrió por su cuenta no se toca.
  if (!c || !c.pestanas.includes(remitente.tab.id)) return null;
  if (m.tipo === 'inicio') return { id: c.id, numero: c.numero, parte: c.parte };
  if (m.id !== c.id) return null;
  if (m.tipo === 'ancho') return ensanchar(c, remitente.tab.windowId, m.volver);
  if (m.tipo === 'vigilar') return vigilar();
  if (m.tipo === 'parte') {
    await guardar({ ...c, parte: m.parte });
    return { ok: true };
  }
  if (m.tipo === 'detalle' || m.fase === 'identidad') await guardar({ ...c, lector: remitente.tab.id });
  const { de: _, ...mensaje } = m;
  await aLaApp(c, m.tipo === 'detalle' ? { ...mensaje, parte: c.parte } : mensaje);
  return { ok: true };
}

chrome.runtime.onMessage.addListener((m, remitente, responder) => {
  if (!remitente.tab || (m?.de !== 'app' && m?.de !== 'cej')) return false;
  if (m.de === 'cej' && m.tipo === 'espera') {
    setTimeout(() => responder({ ok: true }), Math.min(Number(m.ms) || 0, 5000));
    return true;
  }
  if (m.de === 'cej' && m.tipo === 'vigilado') {
    vigilado().then(responder);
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
  if (vigilia) {
    vigilia.pestana = tab.id;
    if (esDeLaVigilia(tab.id, tab.pendingUrl || tab.url)) return;
  }
  enSerie(async () => {
    const c = await leer();
    if (c?.pestanas.includes(tab.openerTabId)) await guardar({ ...c, pestanas: [...c.pestanas, tab.id] });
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
