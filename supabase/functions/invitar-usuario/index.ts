// Alta de un compañero del despacho. Solo administradores.
import { admin, cors, json, quienLlama } from "../_shared/comun.ts";

const ROLES = ["admin", "abogado", "asistente"];

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const db = admin();
  const yo = await quienLlama(req, db);
  if (!yo) return json({ error: "Sesión no válida" }, 401);
  if (yo.rol !== "admin") return json({ error: "Solo un administrador puede invitar" }, 403);

  const { nombre, email, rol } = await req.json().catch(() => ({}));
  const correo = typeof email === "string" ? email.trim().toLowerCase() : "";
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo)) return json({ error: "Correo no válido" }, 400);
  if (typeof nombre !== "string" || !nombre.trim()) return json({ error: "Falta el nombre" }, 400);
  if (!ROLES.includes(rol)) return json({ error: "Rol no válido" }, 400);

  const { data, error } = await db.auth.admin.inviteUserByEmail(correo, {
    data: { nombre: nombre.trim() },
    redirectTo: Deno.env.get("APP_URL") ?? undefined,
  });
  if (error) {
    const existe = /already|registered|exists/i.test(error.message);
    return json({ error: existe ? "Ya hay un usuario con ese correo" : error.message }, existe ? 409 : 500);
  }

  // El disparador crea el perfil desactivado; aquí se le da rol y acceso.
  const { error: e2 } = await db.from("perfiles")
    .update({ nombre: nombre.trim(), rol, activo: true })
    .eq("id", data.user.id);
  if (e2) return json({ error: e2.message }, 500);

  return json({ ok: true, id: data.user.id });
});
