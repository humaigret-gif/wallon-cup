// Fonction Supabase « send-reminders » : envoie les rappels de pronos.
import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

const json = (o: unknown, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { "Content-Type": "application/json" } });

type Row = { user_id: string; endpoint: string; p256dh: string; auth_key: string;
             match_id: string; home_team: string; away_team: string; match_time: string };

Deno.serve(async (req) => {
  // Protection : seul le planificateur connaît ce mot de passe
  if (req.headers.get("x-cron-secret") !== Deno.env.get("CRON_SECRET")) return json({ error: "forbidden" }, 403);

  webpush.setVapidDetails("https://wallon-cup.vercel.app",
    Deno.env.get("VAPID_PUBLIC_KEY")!, Deno.env.get("VAPID_PRIVATE_KEY")!);
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const body = await req.json().catch(() => ({}));
  const test = body?.test === true;

  let rows: Row[] = [];
  if (test) {
    const { data } = await sb.from("push_subscriptions").select("user_id,endpoint,p256dh,auth_key");
    rows = (data ?? []).map((r) => ({ ...r, match_id: "test", home_team: "", away_team: "", match_time: "" }));
  } else {
    const { data, error } = await sb.rpc("pending_reminders");
    if (error) return json({ error: error.message }, 500);
    rows = data ?? [];
  }

  let sent = 0, failed = 0;
  const done = new Set<string>();
  for (const r of rows) {
    const payload = JSON.stringify(test
      ? { title: "🔔 Test Wallon Cup", body: "Les rappels fonctionnent !", tag: "test", url: "/" }
      : { title: "⚽ Pense à ton prono !",
          body: `${r.home_team} – ${r.away_team} commence à ${r.match_time}. Tu n’as pas encore pronostiqué.`,
          tag: "match-" + r.match_id, url: "/" });
    try {
      await webpush.sendNotification({ endpoint: r.endpoint, keys: { p256dh: r.p256dh, auth: r.auth_key } }, payload);
      sent++;
    } catch (e) {
      failed++;
      const code = (e as { statusCode?: number }).statusCode;
      if (code === 404 || code === 410) await sb.from("push_subscriptions").delete().eq("endpoint", r.endpoint);
    }
    if (!test) done.add(r.user_id + "|" + r.match_id);
  }
  if (done.size) {
    await sb.from("push_log").upsert(
      [...done].map((k) => { const [user_id, match_id] = k.split("|"); return { user_id, match_id }; }),
      { onConflict: "user_id,match_id", ignoreDuplicates: true });
  }
  return json({ sent, failed, rows: rows.length });
});
