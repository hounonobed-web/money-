import { readFileSync, existsSync } from "node:fs";
import vm from "node:vm";

const html=readFileSync("index.html","utf8");
const businessHtml=readFileSync("entreprises.html","utf8");
const adminHtml=readFileSync("admin/index.html","utf8");
const businessAdmin=readFileSync("admin/business.js","utf8");
const manifest=JSON.parse(readFileSync("manifest.webmanifest","utf8"));

const checks=[
  ["Main HTML document",html.includes("<!doctype html>")],
  ["French, English, Spanish and Portuguese",["fr:","en:","es:","pt:"].every(x=>html.includes(x))],
  ["Fictional-points disclaimer",/no real money|aucun argent réel|dinero real|dinheiro real/i.test(html)],
  ["Main manifest linked",html.includes('rel="manifest"')],
  ["Privacy page linked",html.includes('href="./privacy.html"')],
  ["App icon exists",existsSync("icon.svg")],
  ["Public service worker exists",existsSync("sw.js")],
  ["Privacy page exists",existsSync("privacy.html")],
  ["Manifest icon exists",manifest.icons?.some(x=>x.src==="./icon.svg")],
  ["No payment collection fields",!/(name=["'](?:card|iban|cvv|payment|bankAccount)["'])/i.test(html)],
  ["Business client portal exists",businessHtml.includes('id="view-client"')],
  ["Business portal uses Supabase Auth",businessHtml.includes("signInWithPassword")],
  ["Business portal reads own requests",businessHtml.includes('rpc("my_business_requests")')],
  ["Business request submission is authenticated",businessHtml.includes('db.rpc("submit_business_integration_request"')],
  ["Business request no longer uses local-only storage",!businessHtml.includes("moneyclick-business-integration-requests-v1")],
  ["Admin can publish a client-facing summary",businessAdmin.includes("p_client_summary")&&businessAdmin.includes("biz-client-")],
  ["Client portal migration exists",existsSync("supabase/migrations/20261226193000_moneyclick_business_client_portal.sql")],
  ["Business admin RLS migration exists",existsSync("supabase/migrations/20261226194500_moneyclick_business_admin_invoker_rls.sql")],
  ["Internal-field protection migration exists",existsSync("supabase/migrations/20261226201000_protect_business_request_internal_fields.sql")]
];

const sources=[];
for(const [name,source] of [
  ["index.html",html],
  ["entreprises.html",businessHtml],
  ["admin/index.html",adminHtml]
]){
  const blocks=[...source.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)].map(m=>m[1]).filter(s=>s.trim());
  blocks.forEach((code,i)=>sources.push([name+" inline script "+(i+1),code]));
}
for(const file of ["plus.js","rewards.js","surveys.js","sw.js","admin/business.js","admin/kyc.js","admin/surveys.js","admin/sw.js"]){
  if(existsSync(file))sources.push([file,readFileSync(file,"utf8")]);
}
for(const [name,source] of sources){
  try{new vm.Script(source);checks.push(["JavaScript syntax: "+name,true]);}
  catch(error){checks.push(["JavaScript syntax: "+name+" — "+error.message,false]);}
}

for(const [label,ok] of checks)console.log((ok?"PASS":"FAIL")+" "+label);
if(checks.some(([,ok])=>!ok))process.exit(1);
