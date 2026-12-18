// Envío de correo con Resend (https://resend.com). Para usar otro proveedor
// basta con cambiar esta función.

const API = "https://api.resend.com/emails";

export interface Correo {
  para: string;
  asunto: string;
  texto: string;
  html?: string;
  responderA?: string;
}

export async function enviarCorreo(c: Correo): Promise<void> {
  const clave = Deno.env.get("RESEND_API_KEY");
  const remitente = Deno.env.get("CORREO_REMITENTE");
  if (!clave || !remitente) {
    throw new Error("Falta configurar RESEND_API_KEY o CORREO_REMITENTE");
  }
  const r = await fetch(API, {
    method: "POST",
    headers: { Authorization: `Bearer ${clave}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      from: remitente,
      to: [c.para],
      subject: c.asunto,
      text: c.texto,
      html: c.html ?? plantillaHtml(c.asunto, c.texto),
      reply_to: c.responderA,
    }),
  });
  if (!r.ok) throw new Error(`Resend ${r.status}: ${await r.text()}`);
}

const escapar = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

/** HTML sobrio, legible en cualquier cliente de correo. */
export function plantillaHtml(titulo: string, texto: string, pie?: string): string {
  const parrafos = texto
    .split(/\n{2,}/)
    .map((p) => `<p style="margin:0 0 14px">${escapar(p).replace(/\n/g, "<br>")}</p>`)
    .join("");
  const despacho = escapar(pie ?? Deno.env.get("NOMBRE_DESPACHO") ?? "");
  return `<!doctype html><html lang="es"><body style="margin:0;background:#f6f4ef">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:32px 12px">
<table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;background:#fff;border:1px solid #e3dfd6;border-radius:6px">
<tr><td style="padding:22px 28px;border-bottom:1px solid #e3dfd6;font:600 17px Georgia,serif;color:#1e2530">${
    escapar(titulo)
  }</td></tr>
<tr><td style="padding:24px 28px;font:15px/1.55 -apple-system,Segoe UI,Helvetica,Arial,sans-serif;color:#1e2530">${parrafos}</td></tr>
${
    despacho
      ? `<tr><td style="padding:14px 28px;border-top:1px solid #e3dfd6;font:12px Helvetica,Arial,sans-serif;color:#6b6f78">${despacho}</td></tr>`
      : ""
  }
</table></td></tr></table></body></html>`;
}
