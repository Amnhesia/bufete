import { createClient, type SupabaseClient } from "@supabase/supabase-js";

export const cors = {
  "Access-Control-Allow-Origin": Deno.env.get("APP_URL") ?? "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function json(cuerpo: unknown, status = 200): Response {
  return new Response(JSON.stringify(cuerpo), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

/** Cliente con la clave de servicio: se salta RLS, usar solo en el servidor. */
export function admin(): SupabaseClient {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );
}

export interface Perfil {
  id: string;
  nombre: string;
  email: string;
  rol: "admin" | "abogado" | "asistente";
  activo: boolean;
}

/** Perfil de quien llama, a partir de su JWT. Null si no es un usuario activo. */
export async function quienLlama(req: Request, db: SupabaseClient): Promise<Perfil | null> {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return null;
  const { data: { user } } = await db.auth.getUser(token);
  if (!user) return null;
  const { data } = await db.from("perfiles").select("*").eq("id", user.id).maybeSingle();
  return data?.activo ? (data as Perfil) : null;
}
