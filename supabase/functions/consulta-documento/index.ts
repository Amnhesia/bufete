// Consulta de DNI (RENIEC) y RUC (SUNAT) a través de RomSystems u otro
// proveedor con la misma forma de URL. El token se guarda como secreto del
// proyecto y nunca llega al navegador:
//
//   supabase secrets set ROMSYSTEMS_TOKEN=... \
//     ROMSYSTEMS_URL_DNI='https://.../dni/{numero}' \
//     ROMSYSTEMS_URL_RUC='https://.../ruc/{numero}'
//
// `{numero}` se sustituye por el documento y `{token}`, si aparece, por el
// token; si no aparece, el token va en la cabecera Authorization.
import { admin, cors, json, quienLlama } from "../_shared/comun.ts";

const FORMATO: Record<string, RegExp> = {
  dni: /^\d{8}$/,
  ruc: /^(10|15|16|17|20)\d{9}$/,
};

function destino(plantilla: string, numero: string, token: string): string {
  const base = plantilla.includes("{numero}")
    ? plantilla.replaceAll("{numero}", numero)
    : `${plantilla.replace(/\/+$/, "")}/${numero}`;
  return base.replaceAll("{token}", encodeURIComponent(token));
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const yo = await quienLlama(req, admin());
  if (!yo) return json({ error: "Sesión no válida" }, 401);

  const { tipo, numero } = await req.json().catch(() => ({}));
  const doc = typeof numero === "string" ? numero.trim() : "";
  if (!(tipo in FORMATO) || !FORMATO[tipo].test(doc)) return json({ error: "Documento no válido" }, 400);

  const plantilla = Deno.env.get(tipo === "ruc" ? "ROMSYSTEMS_URL_RUC" : "ROMSYSTEMS_URL_DNI");
  const token = Deno.env.get("ROMSYSTEMS_TOKEN") ?? "";
  if (!plantilla) return json({ error: "La consulta de documentos no está configurada en el servidor" }, 501);

  const headers: Record<string, string> = { Accept: "application/json" };
  if (token && !plantilla.includes("{token}")) headers.Authorization = `Bearer ${token}`;

  let r: Response;
  try {
    r = await fetch(destino(plantilla, doc, token), { headers, signal: AbortSignal.timeout(12_000) });
  } catch {
    return json({ error: "El servicio de consulta no responde" }, 504);
  }
  if (r.status === 401 || r.status === 403) return json({ error: "El servicio rechaza el token" }, 502);
  if (r.status === 404) return json({ error: `No se encontró el ${tipo.toUpperCase()} ${doc}` }, 404);
  if (!r.ok) return json({ error: `El servicio respondió con error ${r.status}` }, 502);

  // Se devuelve tal cual: la aplicación entiende las formas habituales.
  const cuerpo = await r.json().catch(() => null);
  if (cuerpo === null) return json({ error: "La respuesta del servicio no es JSON" }, 502);
  return json(cuerpo);
});
