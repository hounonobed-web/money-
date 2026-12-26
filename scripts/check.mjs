import { readFileSync, existsSync } from "node:fs";
import vm from "node:vm";
const html=readFileSync("index.html","utf8");
const manifest=JSON.parse(readFileSync("manifest.webmanifest","utf8"));
const checks=[
  ["HTML document",html.includes("<!doctype html>")],
  ["French, English, Spanish and Portuguese",["fr:","en:","es:","pt:"].every(x=>html.includes(x))],
  ["Fictional-points disclaimer",/no real money|aucun argent réel|dinero real|dinheiro real/i.test(html)],
  ["Manifest linked",html.includes('rel="manifest"')],
  ["Privacy page linked",html.includes('href="./privacy.html"')],
  ["App icon exists",existsSync("icon.svg")],
  ["Service worker exists",existsSync("sw.js")],
  ["Privacy page exists",existsSync("privacy.html")],
  ["Manifest icon exists",manifest.icons?.some(x=>x.src==="./icon.svg")],
  ["No payment collection fields",!/(name=["'](?:card|iban|cvv|payment|bankAccount)["'])/i.test(html)]
];
const scripts=[...html.matchAll(/<script>([\s\S]*?)<\/script>/gi)].map(x=>x[1]);
if(!scripts.length)checks.push(["Inline application script",false]);
scripts.forEach((source,i)=>{try{new vm.Script(source);checks.push(["JavaScript syntax (script "+(i+1)+")",true]);}catch(e){checks.push(["JavaScript syntax: "+e.message,false]);}});
for(const f of ["plus.js","rewards.js","surveys.js","sw.js"]){try{new vm.Script(readFileSync(f,"utf8"));checks.push(["JavaScript syntax ("+f+")",true]);}catch(e){checks.push([f+": "+e.message,false]);}}
for(const [label,ok] of checks)console.log((ok?"PASS":"FAIL")+" "+label);
if(checks.some(([,ok])=>!ok))process.exit(1);
