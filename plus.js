(()=>{
const F={
fr:"Missions du jour et de la semaine|Jour|Semaine|Réclamer|Réclamée|Tout|Mois|Mon profil|Pseudo affiché au classement (2 à 20 caractères)|Enregistrer|Enregistré.|Affichage|Mode clair|Grand texte|Sons et vibrations|Partager mes points sur WhatsApp|Installer l’application|Comment ça marche|Chaque clic donne 10 points, et 25 points de plus tous les 25 clics. Réclamez vos missions et le bonus quotidien. Les points n’ont aucune valeur en argent.|Contacter l’équipe|Votre message|Envoyer|Message envoyé.|Mes données|Télécharger mes données|Supprimer mon compte|Supprimer définitivement votre compte et toute votre progression ?|Règlement|J’ai joué à MoneyClick : {n} points !|Palier {n} atteint !",
en:"Daily and weekly missions|Day|Week|Claim|Claimed|All time|Month|My profile|Nickname shown in the ranking (2 to 20 characters)|Save|Saved.|Display|Warm theme|Large text|Sounds and vibration|Share my points on WhatsApp|Install the app|How it works|Each click gives 10 points, plus 25 points every 25 clicks. Claim your missions and daily bonus. Points have no cash value.|Contact the team|Your message|Send|Message sent.|My data|Download my data|Delete my account|Permanently delete your account and all progress?|Rules|I played MoneyClick: {n} points!|Level {n} reached!",
es:"Misiones del día y de la semana|Día|Semana|Reclamar|Reclamada|Total|Mes|Mi perfil|Apodo visible en la clasificación (2 a 20 caracteres)|Guardar|Guardado.|Pantalla|Tema cálido|Texto grande|Sonidos y vibración|Compartir mis puntos en WhatsApp|Instalar la aplicación|Cómo funciona|Cada clic da 10 puntos, más 25 puntos cada 25 clics. Reclama tus misiones y el bono diario. Los puntos no tienen valor en dinero.|Contactar al equipo|Tu mensaje|Enviar|Mensaje enviado.|Mis datos|Descargar mis datos|Eliminar mi cuenta|¿Eliminar definitivamente tu cuenta y todo tu progreso?|Reglamento|¡Jugué a MoneyClick: {n} puntos!|¡Nivel {n} alcanzado!",
pt:"Missões do dia e da semana|Dia|Semana|Resgatar|Resgatada|Geral|Mês|Meu perfil|Apelido exibido na classificação (2 a 20 caracteres)|Salvar|Salvo.|Exibição|Tema acolhedor|Texto grande|Sons e vibração|Compartilhar meus pontos no WhatsApp|Instalar o aplicativo|Como funciona|Cada clique dá 10 pontos, mais 25 pontos a cada 25 cliques. Resgate missões e o bônus diário. Os pontos não têm valor em dinheiro.|Falar com a equipe|Sua mensagem|Enviar|Mensagem enviada.|Meus dados|Baixar meus dados|Excluir minha conta|Excluir definitivamente sua conta e todo o progresso?|Regulamento|Joguei MoneyClick: {n} pontos!|Nível {n} alcançado!"};
const K="periods day week claim claimed all month profile nickHint save saved display light big sound share install how howText contact message send sent data export remove removeAsk rules shareText levelUp".split(" ");
const M=window.MC,$=id=>document.getElementById(id),esc=M.esc;
const t=k=>F[M.lang()].split("|")[K.indexOf(k)];
const pref=k=>{try{return localStorage.getItem("mc-"+k)==="1";}catch{return false;}};
const setPref=(k,v)=>{try{localStorage.setItem("mc-"+k,v?"1":"0");}catch{}};
const card=html=>{const d=document.createElement("div");d.className="card";d.innerHTML=html;return d;};
const page=id=>document.querySelector('[data-page="'+id+'"]');
const news=document.createElement("div");news.className="card";news.hidden=true;$("app").prepend(news);
page("missions").prepend(card('<h2 data-x="periods"></h2><div id="periods"></div>'));
page("rank").firstElementChild.insertBefore(card('<div class="row">'+["all","week","month"].map(p=>'<button data-period="'+p+'" data-x="'+p+'"></button>').join("")+"</div>"),$("board"));
const acc=page("account");
acc.insertBefore(card('<h2 data-x="profile"></h2><label class="small muted" for="nick" data-x="nickHint"></label><input id="nick" maxlength="20"><button class="wide" id="nick-save" data-x="save"></button><button class="wide" id="share" data-x="share"></button>'),acc.children[1]);
acc.append(card('<h2 data-x="display"></h2>'+["light","big","sound"].map(k=>'<label class="row"><span data-x="'+k+'"></span><input type="checkbox" data-pref="'+k+'"></label>').join("")+'<button class="wide" id="install" data-x="install" hidden></button>'),
card('<details><summary data-x="how"></summary><p class="muted" data-x="howText"></p></details>'),
card('<h2 data-x="contact"></h2><textarea id="msg" maxlength="1000" rows="3"></textarea><button class="wide" id="msg-send" data-x="send"></button>'),
card('<h2 data-x="data"></h2><button class="wide" id="export" data-x="export"></button><button class="wide danger" id="remove" data-x="remove"></button>'));
page("admin").append(card('<h2>Statistiques</h2><div id="stats"></div>'),card('<h2>Annonce aux joueurs</h2><textarea id="announce" maxlength="300" rows="2"></textarea><button class="wide" id="announce-send">Publier</button>'),card('<h2>Joueurs</h2><input id="search" placeholder="Nom, pseudo ou e-mail"><div id="players"></div>'),card('<h2>Messages reçus</h2><div id="inbox"></div>'),card('<h2>Journal</h2><div id="log"></div>'));
const rules=document.createElement("a");rules.href="./reglement.html";rules.dataset.x="rules";document.querySelector("footer").append(" · ",rules);
function labels(){document.querySelectorAll("[data-x]").forEach(e=>e.textContent=t(e.dataset.x));}
function prefs(){document.documentElement.classList.toggle("light",pref("light"));document.documentElement.classList.toggle("big",pref("big"));document.querySelectorAll("[data-pref]").forEach(c=>c.checked=pref(c.dataset.pref));}
document.querySelectorAll("[data-pref]").forEach(c=>c.onchange=()=>{setPref(c.dataset.pref,c.checked);prefs();});
let period="all",lastLevel=0,points=0,owner=null;
async function board(){const r=await M.db().rpc("leaderboard_by",{p_period:period});if(r.error)return;
document.querySelectorAll("[data-period]").forEach(b=>b.classList.toggle("primary",b.dataset.period===period));
$("board").innerHTML=r.data.map(x=>'<div class="item row'+(x.is_me?" me":"")+'"><span><b>'+esc(x.rank)+".</b> "+esc(x.player)+"</span><b>"+esc(x.points)+"</b></div>").join("");}
document.querySelectorAll("[data-period]").forEach(b=>b.onclick=()=>{period=b.dataset.period;board();});
async function update(info){
labels();const user=M.user();if(!user)return;const db=M.db();
if(owner!==user.id){owner=user.id;lastLevel=0;$("nick").value="";$("msg").value="";}
points=info.points;
if(info.ok&&lastLevel&&info.level>lastLevel)M.say(t("levelUp").replace("{n}",info.level));lastLevel=info.level;
const [a,p]=await Promise.all([db.rpc("latest_announcement"),db.from("profiles").select("nickname").eq("id",user.id).single()]);
news.textContent=a.data||"";news.hidden=!a.data;
if(!p.error&&document.activeElement!==$("nick"))$("nick").value=p.data.nickname||"";
if(!info.ok){$("periods").innerHTML="";return;}
const m=await db.rpc("period_missions");if(!m.error)$("periods").innerHTML=m.data.map(x=>'<div class="item row"><div><b>'+t(x.mission)+'</b><div class="small muted">'+Math.min(+x.done,+x.target)+" / "+esc(x.target)+" · +"+esc(x.reward)+'</div></div><button data-p="'+esc(x.mission)+'"'+(x.claimed||x.done<x.target?" disabled":"")+">"+t(x.claimed?"claimed":"claim")+"</button></div>").join("");
board();}
addEventListener("mc:refresh",e=>update(e.detail));
addEventListener("mc:labels",()=>{labels();});
const act=(id,fn)=>$(id).onclick=()=>M.once(fn);
const call=async(n,a)=>{const r=await M.db().rpc(n,a);if(r.error)throw r.error;return r.data;};
$("periods").onclick=e=>{const b=e.target.closest("[data-p]");if(b)M.once(async()=>{await call("claim_period_mission",{p_mission:b.dataset.p});await M.refresh();});};
act("nick-save",async()=>{const v=$("nick").value.trim();const r=await M.db().from("profiles").update({nickname:v||null}).eq("id",M.user().id);if(r.error)throw r.error;M.say(t("saved"));board();});
$("share").onclick=()=>open("https://wa.me/?text="+encodeURIComponent(t("shareText").replace("{n}",points)+" "+location.origin+location.pathname+"?ref="+M.user().id.slice(0,8)),"_blank","noopener");
act("msg-send",async()=>{const v=$("msg").value.trim();if(v.length<3)return;await call("send_message",{p_body:v});$("msg").value="";M.say(t("sent"));});
act("export",async()=>{const db=M.db(),id=M.user().id;const out={email:M.user().email};
for(const [table,col] of [["profiles","id"],["player_stats","user_id"],["mission_claims","user_id"],["point_events","user_id"]]){const rows=[];for(let from=0;;from+=1000){const r=await db.from(table).select("*").eq(col,id).range(from,from+999);if(r.error)throw r.error;rows.push(...r.data);if(r.data.length<1000)break;}out[table]=rows;}
const a=document.createElement("a");a.href=URL.createObjectURL(new Blob([JSON.stringify(out,null,2)],{type:"application/json"}));a.download="moneyclick-donnees.json";a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);});
act("remove",async()=>{if(!confirm(t("removeAsk")))return;await call("delete_my_account");await M.db().auth.signOut({scope:"local"});location.replace(location.pathname);});
let audio;$("tap").addEventListener("click",()=>{if(!pref("sound"))return;try{audio??=new AudioContext();const o=audio.createOscillator(),g=audio.createGain();o.frequency.value=660;g.gain.value=.05;o.connect(g).connect(audio.destination);o.start();o.stop(audio.currentTime+.06);}catch{}navigator.vibrate?.(15);});
let prompt;addEventListener("beforeinstallprompt",e=>{e.preventDefault();prompt=e;$("install").hidden=false;});
$("install").onclick=async()=>{await prompt?.prompt();prompt=null;$("install").hidden=true;};
async function admin(){if(M.user()?.app_metadata?.moneyclick_role!=="admin")return;const r=await M.db().rpc("admin_overview",{p_search:$("search").value.trim()});if(r.error)return M.say(r.error.message);const d=r.data,date=v=>new Date(v).toLocaleString("fr");
$("stats").textContent=d.players+" inscrits · "+d.approved+" validés · "+d.active_today+" actifs aujourd’hui · "+d.clicks+" clics";
$("players").innerHTML=d.list.map(p=>'<div class="item row small"><span><b>'+esc(p.name)+(p.nickname?" ("+esc(p.nickname)+")":"")+'</b><br>'+esc(p.email)+'</span><button data-u="'+esc(p.id)+'" data-d="'+(p.status==="approved"?"rejected":"approved")+'">'+(p.status==="approved"?"Suspendre":"Réactiver")+"</button></div>").join("");
$("inbox").innerHTML=d.messages.map(m=>'<div class="item small"><b>'+esc(m.email)+"</b> · "+date(m.created_at)+"<br>"+esc(m.body)+"</div>").join("")||'<p class="muted">Aucun message.</p>';
$("log").innerHTML=d.log.map(l=>'<div class="item small">'+date(l.created_at)+" — "+esc(l.action)+"</div>").join("");}
$("admin-tab").addEventListener("click",admin);$("search").oninput=()=>{clearTimeout(admin.t);admin.t=setTimeout(admin,300);};
$("players").onclick=e=>{const b=e.target.closest("[data-u]");if(b&&confirm(b.textContent+" ce compte ?"))M.once(async()=>{await call("review_player",{p_user_id:b.dataset.u,p_decision:b.dataset.d});await admin();});};
act("announce-send",async()=>{const v=$("announce").value.trim();if(!v)return;await call("admin_announce",{p_body:v});$("announce").value="";M.say("Annonce publiée.");await admin();await M.refresh();});
prefs();labels();
})();
