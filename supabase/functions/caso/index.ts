// Consulta pública del cliente: valida el enlace y devuelve solo lo que el
// estudio ha decidido mostrar. Se llama sin sesión (verify_jwt = false); el
// secreto es la clave aleatoria del enlace.
import { admin, json } from "../_shared/comun.ts";

const NO_EXISTE = "Este enlace no existe o el estudio lo anuló.";

const ESTADOS: Record<string, string> = {
  abierto: "Abierto",
  tramite: "En trámite",
  suspendido: "Suspendido",
  archivado: "Archivado",
};
const TIPOS: Record<string, string> = {
  vencimiento: "Vencimiento",
  audiencia: "Audiencia",
  reunion: "Reunión",
  tarea: "Tarea",
};
const CATEGORIAS: Record<string, string> = {
  resolucion: "Resolución",
  cedula: "Cédula o notificación",
  escrito: "Escrito presentado",
  prueba: "Prueba o anexo",
  contrato: "Documento del cliente",
  otro: "Otro",
};

/** Comienzo del día de hoy en Lima (UTC−5, sin horario de verano). */
function inicioDeHoyEnLima(): Date {
  const lima = new Date(Date.now() - 5 * 3600_000);
  lima.setUTCHours(0, 0, 0, 0);
  return new Date(lima.getTime() + 5 * 3600_000);
}

function fechaCorta(iso: string): string {
  const d = new Date(new Date(iso).getTime() - 5 * 3600_000);
  const dos = (n: number) => String(n).padStart(2, "0");
  return `${dos(d.getUTCDate())}/${dos(d.getUTCMonth() + 1)}/${d.getUTCFullYear()}`;
}

// La página del cliente se abre desde cualquier sitio: la protege la clave
// del enlace, no el origen.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const responder = (cuerpo: unknown, status = 200) => {
  const r = json(cuerpo, status);
  for (const [k, v] of Object.entries(cors)) r.headers.set(k, v);
  r.headers.set("Cache-Control", "no-store");
  return r;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return responder({ error: "Método no permitido" }, 405);

  const { token, archivo } = await req.json().catch(() => ({}));
  if (typeof token !== "string" || !/^[A-Za-z0-9_-]{32,64}$/.test(token)) {
    return responder({ error: NO_EXISTE }, 404);
  }

  const db = admin();
  const { data: enlace, error } = await db.from("enlaces_cliente").select("*").eq("token", token)
    .maybeSingle();
  if (error) return responder({ error: "No se pudo consultar el enlace." }, 500);
  if (!enlace || enlace.revocado) return responder({ error: NO_EXISTE }, 404);
  if (enlace.expira && new Date(enlace.expira) <= new Date()) {
    return responder(
      { error: `Este enlace venció el ${fechaCorta(enlace.expira)}. Pide uno nuevo a tu abogado.` },
      410,
    );
  }

  // Descarga de un documento compartido: dirección firmada de 5 minutos.
  if (archivo !== undefined) {
    if (typeof archivo !== "string") return responder({ error: "Documento no válido" }, 400);
    const { data: a } = await db.from("archivos").select("ruta, nombre")
      .eq("id", archivo).eq("expediente_id", enlace.expediente_id).eq("compartido", true).maybeSingle();
    if (!a) return responder({ error: "El documento ya no está disponible." }, 404);
    const { data: firmado, error: e } = await db.storage.from("expedientes").createSignedUrl(a.ruta, 300);
    if (e || !firmado) return responder({ error: "No se pudo preparar la descarga." }, 500);
    return responder({ url: firmado.signedUrl });
  }

  const { data: exp } = await db.from("expedientes").select("*").eq("id", enlace.expediente_id).maybeSingle();
  if (!exp) return responder({ error: "El expediente ya no está disponible." }, 404);

  const [ajustes, cliente, responsable, plazos, actuaciones, archivos] = await Promise.all([
    db.from("ajustes").select("despacho").eq("id", 1).maybeSingle(),
    db.from("clientes").select("nombre").eq("id", exp.cliente_id).maybeSingle(),
    exp.responsable_id
      ? db.from("perfiles").select("nombre, email").eq("id", exp.responsable_id).maybeSingle()
      : Promise.resolve({ data: null }),
    // Audiencias, reuniones y lo marcado para avisar al cliente; nunca las tareas internas.
    db.from("plazos").select("titulo, fecha, tipo, todo_el_dia, lugar")
      .eq("expediente_id", exp.id).eq("completado", false)
      .gte("fecha", inicioDeHoyEnLima().toISOString())
      .or("tipo.in.(audiencia,reunion),avisar_cliente.eq.true")
      .order("fecha").limit(20),
    db.from("actuaciones").select("fecha, texto")
      .eq("expediente_id", exp.id).eq("visible_cliente", true)
      .order("fecha", { ascending: false }).limit(50),
    db.from("archivos").select("id, nombre, categoria, tamano, fecha, creado")
      .eq("expediente_id", exp.id).eq("compartido", true),
  ]);
  for (const r of [plazos, actuaciones, archivos]) {
    if (r.error) return responder({ error: "No se pudo preparar la consulta." }, 500);
  }

  await db.rpc("anotar_visita", { enlace: enlace.id });

  const documentos = [...(archivos.data ?? [])]
    .sort((a, b) => (b.fecha ?? b.creado).localeCompare(a.fecha ?? a.creado));

  return responder({
    despacho: ajustes.data?.despacho ?? "",
    referencia: exp.referencia,
    titulo: exp.titulo,
    estado: ESTADOS[exp.estado] ?? exp.estado,
    cliente: cliente.data?.nombre ?? null,
    autos: exp.autos,
    organo: exp.organo,
    materia: exp.materia,
    proceso: exp.procedimiento,
    abogado: responsable.data?.nombre || null,
    abogado_email: responsable.data?.email ?? null,
    expira: enlace.expira,
    consultado: new Date().toISOString(),
    proximas: (plazos.data ?? []).map((p) => ({
      fecha: p.fecha,
      todo_el_dia: p.todo_el_dia,
      titulo: p.titulo,
      tipo: TIPOS[p.tipo] ?? p.tipo,
      lugar: p.lugar,
    })),
    novedades: actuaciones.data ?? [],
    documentos: documentos.map((a) => ({
      id: a.id,
      nombre: a.nombre,
      categoria: CATEGORIAS[a.categoria] ?? a.categoria,
      tamano: a.tamano,
      fecha: a.fecha,
    })),
  });
});
