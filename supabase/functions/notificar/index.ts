// Correo manual desde la ficha de un expediente.
import { admin, cors, json, quienLlama } from "../_shared/comun.ts";
import { enviarCorreo } from "../_shared/correo.ts";

const correoValido = (s: unknown): s is string =>
  typeof s === "string" && /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(s.trim());

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const db = admin();
  const yo = await quienLlama(req, db);
  if (!yo) return json({ error: "Sesión no válida" }, 401);

  const { destinatario, asunto, cuerpo, expediente_id } = await req.json().catch(() => ({}));
  if (!correoValido(destinatario)) return json({ error: "Destinatario no válido" }, 400);
  if (typeof asunto !== "string" || !asunto.trim() || typeof cuerpo !== "string" || !cuerpo.trim()) {
    return json({ error: "Faltan el asunto o el mensaje" }, 400);
  }
  if (asunto.length > 300 || cuerpo.length > 20000) return json({ error: "Mensaje demasiado largo" }, 400);

  const { data: fila, error } = await db.from("notificaciones").insert({
    destinatario: destinatario.trim(),
    asunto: asunto.trim(),
    tipo: "manual",
    expediente_id: expediente_id ?? null,
  }).select("id").single();
  if (error) return json({ error: error.message }, 500);

  try {
    await enviarCorreo({
      para: destinatario.trim(),
      asunto: asunto.trim(),
      texto: cuerpo,
      responderA: yo.email,
    });
    await db.from("notificaciones").update({ estado: "enviada" }).eq("id", fila.id);
    if (expediente_id) {
      await db.from("actuaciones").insert({
        expediente_id,
        texto: `Correo al cliente: «${asunto.trim()}»`,
        autor_id: yo.id,
      });
    }
    return json({ ok: true });
  } catch (e) {
    const msg = e instanceof Error ? e.message : String(e);
    await db.from("notificaciones").update({ estado: "error", error: msg }).eq("id", fila.id);
    return json({ error: "No se ha podido enviar el correo" }, 502);
  }
});
