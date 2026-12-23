// Une la página de Bufete con el complemento. Los mensajes van y vienen con
// window.postMessage, solo dentro de la misma página y del mismo origen.
(() => {
  'use strict';
  const CANAL = 'bufete-cej';
  // Tras actualizar el complemento queda en la página el guion anterior, ya
  // desconectado: ese se calla y responde el nuevo.
  const vivo = () => {
    try {
      return Boolean(chrome.runtime?.id);
    } catch {
      return false;
    }
  };
  if (globalThis.__puenteBufete?.()) return;
  globalThis.__puenteBufete = vivo;

  const { version } = chrome.runtime.getManifest();
  const aLaApp = (m) => window.postMessage({ ...m, canal: CANAL, de: 'complemento' }, location.origin);

  window.addEventListener('message', async (e) => {
    const m = e.data;
    if (!vivo() || e.source !== window || e.origin !== location.origin) return;
    if (m?.canal !== CANAL || m.de !== 'app') return;
    if (m.tipo === 'hola') return aLaApp({ tipo: 'hola', version });
    try {
      const r = await chrome.runtime.sendMessage(m);
      if (r?.error) aLaApp({ tipo: 'fallo', id: m.id, detalle: r.error });
    } catch {
      aLaApp({ tipo: 'fallo', id: m.id, detalle: 'El complemento no responde. Recarga la página e inténtalo otra vez.' });
    }
  });

  chrome.runtime.onMessage.addListener((m) => {
    if (m?.para === 'app') aLaApp(m.mensaje);
  });

  document.documentElement.dataset.bufeteCej = version;
  aLaApp({ tipo: 'hola', version });
  // La página se acaba de cargar: si quedó una consulta a medias, ya no la espera nadie.
  chrome.runtime.sendMessage({ de: 'app', tipo: 'inicio' }).catch(() => {});
})();
