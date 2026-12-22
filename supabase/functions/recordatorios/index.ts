// Recordatorios diarios. La lanza pg_cron cada mañana (ver migraciones).
//
// - Al responsable de cada plazo: `aviso_dias` antes y el mismo día.
// - Al cliente, si el plazo lo indica: con la misma antelación.
// - Al responsable, el día siguiente a un vencimiento que nadie marcó como hecho.
// - Los lunes, si está activado, la agenda de la semana a cada abogado, con
//   los expedientes judiciales que llevan tiempo sin revisar en el CEJ.
//
// Cada envío lleva una clave única, así que relanzar la función el mismo día
// no duplica correos.
import { admin, json } from "../_shared/comun.ts";
import { enviarCorreo } from "../_shared/correo.ts";

const ZONA = Deno.env.get("ZONA_HORARIA") ?? "America/Lima";
const APP = Deno.env.get("APP_URL") ?? "";

const diaLocal = (d: Date) =>
  new Intl.DateTimeFormat("en-CA", { timeZone: ZONA, year: "numeric", month: "2-digit", day: "2-digit" })
    .format(d);

const diasEntre = (a: string, b: string) =>
  Math.round((Date.parse(b + "T00:00:00Z") - Date.parse(a + "T00:00:00Z")) / 86_400_000);

const fechaLarga = (d: Date, conHora: boolean) =>
  new Intl.DateTimeFormat("es-PE", {
    timeZone: ZONA,
    weekday: "long",
    day: "numeric",
    month: "long",
    ...(conHora ? { hour: "2-digit", minute: "2-digit" } : {}),
  }).format(d);

const TIPOS: Record<string, string> = {
  vencimiento: "Vencimiento",
  audiencia: "Audiencia",
  reunion: "Reunión",
  tarea: "Tarea",
};

interface Persona {
  nombre: string;
  email: string | null;
  avisos_correo: boolean;
  activo?: boolean;
}
// Número de expediente judicial: 00123-2026-0-1801-JR-CI-05.
const NUMERO_JUDICIAL =
  /\d{1,5}\s*-\s*\d{4}\s*-\s*\d{1,3}\s*-\s*\d{4}\s*-\s*[A-Za-z]{2}\s*-\s*[A-Za-z]{2}\s*-\s*\d{1,2}/;

interface Fila {
  id: string;
  titulo: string;
  fecha: string;
  tipo: string;
  todo_el_dia: boolean;
  lugar: string | null;
  aviso_dias: number;
  avisar_cliente: boolean;
  responsable: Persona | null;
  expediente: { referencia: string; titulo: string; cliente: Persona | null } | null;
}

Deno.serve(async (req) => {
  const secreto = Deno.env.get("CRON_SECRET");
  if (!secreto || req.headers.get("x-cron-secret") !== secreto) {
    return json({ error: "No autorizado" }, 401);
  }

  const db = admin();
  const ahora = new Date();
  const hoy = diaLocal(ahora);
  const desde = new Date(ahora.getTime() - 2 * 86_400_000).toISOString();
  const hasta = new Date(ahora.getTime() + 62 * 86_400_000).toISOString();

  const { data: ajustes } = await db.from("ajustes").select("*").eq("id", 1).single();
  const { data, error } = await db
    .from("plazos")
    .select(`id, titulo, fecha, tipo, todo_el_dia, lugar, aviso_dias, avisar_cliente,
      responsable:perfiles!plazos_responsable_id_fkey(nombre, email, avisos_correo, activo),
      expediente:expedientes(referencia, titulo, cliente:clientes(nombre, email, avisos_correo))`)
    .eq("completado", false)
    .gte("fecha", desde)
    .lte("fecha", hasta)
    .order("fecha");
  if (error) return json({ error: error.message }, 500);

  const plazos = (data ?? []) as unknown as Fila[];
  const resultado = { enviados: 0, omitidos: 0, errores: 0 };

  async function avisar(clave: string, para: string, asunto: string, texto: string, plazoId?: string) {
    // Reserva la clave antes de enviar: si ya existe, ya se mandó.
    const { data: fila, error } = await db.from("notificaciones")
      .insert({ clave, destinatario: para, asunto, tipo: "recordatorio", plazo_id: plazoId ?? null })
      .select("id").single();
    if (error) {
      resultado.omitidos++;
      return;
    }
    try {
      await enviarCorreo({ para, asunto, texto });
      await db.from("notificaciones").update({ estado: "enviada" }).eq("id", fila.id);
      resultado.enviados++;
    } catch (e) {
      await db.from("notificaciones")
        .update({ estado: "error", error: e instanceof Error ? e.message : String(e) })
        .eq("id", fila.id);
      resultado.errores++;
    }
  }

  const puedeRecibir = (p: Persona | null): p is Persona & { email: string } =>
    !!p?.email && p.avisos_correo && p.activo !== false;

  for (const p of plazos) {
    const fecha = new Date(p.fecha);
    const faltan = diasEntre(hoy, diaLocal(fecha));
    const exp = p.expediente;
    const cuando = fechaLarga(fecha, !p.todo_el_dia);
    const detalle = [
      `${TIPOS[p.tipo] ?? "Plazo"}: ${p.titulo}`,
      exp ? `Expediente: ${exp.referencia} · ${exp.titulo}` : null,
      `Fecha: ${cuando}`,
      p.lugar ? `Lugar: ${p.lugar}` : null,
    ].filter(Boolean).join("\n");

    const r = p.responsable;
    if (puedeRecibir(r)) {
      if (faltan === p.aviso_dias || faltan === 0) {
        const cuandoCorto = faltan === 0 ? "hoy" : faltan === 1 ? "mañana" : `en ${faltan} días`;
        await avisar(
          `plazo:${p.id}:${r.email}:${hoy}`,
          r.email,
          `${TIPOS[p.tipo] ?? "Plazo"} ${cuandoCorto}: ${p.titulo}${exp ? ` (${exp.referencia})` : ""}`,
          `Hola, ${r.nombre.split(" ")[0]}:\n\n${detalle}\n\n${APP ? `Agenda: ${APP}/calendario` : ""}`
            .trim(),
          p.id,
        );
      } else if (faltan === -1 && p.tipo === "vencimiento") {
        await avisar(
          `vencido:${p.id}:${r.email}`,
          r.email,
          `Plazo vencido sin marcar: ${p.titulo}${exp ? ` (${exp.referencia})` : ""}`,
          `Ayer vencía este plazo y sigue pendiente en la agenda. Si ya está cumplido, márcalo como hecho.\n\n${detalle}`,
          p.id,
        );
      }
    }

    const c = exp?.cliente ?? null;
    if (
      p.avisar_cliente && puedeRecibir(c) && (faltan === p.aviso_dias || (faltan === 1 && p.aviso_dias > 1))
    ) {
      await avisar(
        `cliente:${p.id}:${c.email}:${hoy}`,
        c.email,
        `Recordatorio: ${p.titulo}`,
        `Estimado/a cliente:\n\nLe recordamos la siguiente cita relacionada con su asunto:\n\n${detalle}\n\n` +
          `Si tiene cualquier duda, responda a este correo o llámenos.\n\n${ajustes?.despacho ?? ""}`,
        p.id,
      );
    }
  }

  // Agenda semanal de los lunes.
  const esLunes =
    new Intl.DateTimeFormat("en-US", { timeZone: ZONA, weekday: "short" }).format(ahora) === "Mon";
  if (esLunes && ajustes?.resumen_semanal) {
    type Resumen = { persona: Persona & { email: string }; lineas: string[]; cej: string[] };
    const porPersona = new Map<string, Resumen>();
    const de = (r: Persona & { email: string }) => {
      const item = porPersona.get(r.email) ?? { persona: r, lineas: [], cej: [] };
      porPersona.set(r.email, item);
      return item;
    };
    for (const p of plazos) {
      const faltan = diasEntre(hoy, diaLocal(new Date(p.fecha)));
      if (faltan < 0 || faltan > 6 || !puedeRecibir(p.responsable)) continue;
      de(p.responsable).lineas.push(
        `· ${fechaLarga(new Date(p.fecha), !p.todo_el_dia)} — ${p.titulo}` +
          (p.expediente ? ` (${p.expediente.referencia})` : ""),
      );
    }

    // Expedientes judiciales en curso sin revisar en el CEJ desde hace cej_dias.
    const cejDias = Number(ajustes.cej_dias ?? 7);
    if (cejDias > 0) {
      const { data: expedientes } = await db.from("expedientes")
        .select(`referencia, titulo, autos, cej_revisado,
          responsable:perfiles!expedientes_responsable_id_fkey(nombre, email, avisos_correo, activo)`)
        .neq("estado", "archivado")
        .not("autos", "is", null);
      for (
        const e of (expedientes ?? []) as unknown as {
          referencia: string;
          titulo: string;
          autos: string;
          cej_revisado: string | null;
          responsable: Persona | null;
        }[]
      ) {
        if (!NUMERO_JUDICIAL.test(e.autos) || !puedeRecibir(e.responsable)) continue;
        const dias = e.cej_revisado ? diasEntre(diaLocal(new Date(e.cej_revisado)), hoy) : null;
        if (dias !== null && dias < cejDias) continue;
        de(e.responsable).cej.push(
          `· ${e.autos} — ${e.titulo} (${dias === null ? "nunca revisado" : `hace ${dias} días`})`,
        );
      }
    }

    for (const { persona, lineas, cej } of porPersona.values()) {
      const partes = [];
      if (lineas.length) partes.push(`Esto es lo que tienes esta semana:\n\n${lineas.join("\n")}`);
      if (cej.length) {
        const enlace = APP ? `\n\nSeguimiento del CEJ: ${APP.replace(/\/+$/, "")}/cej` : "";
        partes.push(`Por revisar en el CEJ:\n\n${cej.join("\n")}${enlace}`);
      }
      const asunto = [
        lineas.length ? `${lineas.length} ${lineas.length === 1 ? "plazo" : "plazos"}` : "",
        cej.length ? `${cej.length} por revisar en el CEJ` : "",
      ].filter(Boolean).join(" y ");
      await avisar(
        `semana:${persona.email}:${hoy}`,
        persona.email,
        `Tu semana: ${asunto}`,
        `Buenos días, ${persona.nombre.split(" ")[0]}. ${partes.join("\n\n")}${APP ? `\n\n${APP}` : ""}`,
      );
    }
  }

  return json({ dia: hoy, ...resultado });
});
