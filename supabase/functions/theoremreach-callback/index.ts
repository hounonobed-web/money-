import { createClient } from "npm:@supabase/supabase-js@2";

// Rappel serveur TheoremReach : la signature HMAC-SHA1 couvre l'URL complète sans "&hash=".
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const reply = (text: string, status = 200) => new Response(text, { status });

async function sign(secret: string, data: string) {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey("raw", enc.encode(secret), { name: "HMAC", hash: "SHA-1" }, false, ["sign"]);
  const raw = new Uint8Array(await crypto.subtle.sign("HMAC", key, enc.encode(data)));
  return btoa(String.fromCharCode(...raw)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
}

function same(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("THEOREMREACH_SECRET");
  if (!secret) return reply("not configured", 503);
  const url = new URL(req.url);
  const match = url.search.match(/^(.*)&hash=([^&]*)$/);
  if (!match) return reply("missing hash", 403);
  const signed = `${Deno.env.get("SUPABASE_URL")}/functions/v1/theoremreach-callback${match[1]}`;
  if (!same(await sign(secret, signed), decodeURIComponent(match[2]).replace(/=/g, ""))) {
    return reply("bad hash", 403);
  }
  const q = url.searchParams;
  if (q.get("debug") === "true") return reply("debug ok");
  const user = q.get("user_id") ?? "";
  const tx = q.get("tx_id") ?? "";
  const points = Math.trunc(Number(q.get("reward")));
  if (!UUID.test(user) || !tx || !Number.isFinite(points) || Math.abs(points) > 1_000_000) return reply("ignored");
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await db.rpc("credit_offerwall", {
    p_user: user, p_tx: tx, p_points: points, p_reversal: q.get("reversal") === "true" || points < 0,
  });
  return error ? reply("error", 500) : reply(data);
});
