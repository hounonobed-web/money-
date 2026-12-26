(()=> {
"use strict";
const M=window.MC;
if(!M)return;
const $=id=>document.getElementById(id);
const esc=M.esc;
const style=document.createElement("style");
style.textContent=`
#app>[data-page="rewards"]{max-width:850px}
#app>[data-page="rewards"] .reward-hero{background:linear-gradient(120deg,#14243d,#263f5e);color:#fff;border:0}
#app>[data-page="rewards"] .reward-hero h2{color:#f3d899}
#app>[data-page="rewards"] .reward-hero p{color:#d1dbea}
#app>[data-page="rewards"] .reward-form{display:grid;gap:10px}
#app>[data-page="rewards"] .reward-form input{max-width:260px}
#app>[data-page="rewards"] .reward-notice{padding:13px 15px;border-radius:12px;background:#fff8e8;border:1px solid #ead7ad;color:#79591f;font-size:13px}
#app>[data-page="rewards"] .reward-status{font-size:12px;border-radius:20px;padding:5px 9px;background:#f1f3f7;color:#5f6b7c}
#app>[data-page="rewards"] .reward-status.pending{background:#fff5dd;color:#89651f}
#app>[data-page="rewards"] .reward-status.accepted_test{background:#eaf6ef;color:#20744e}
#app>[data-page="rewards"] .reward-status.rejected{background:#fff0f0;color:#a43e48}
#app>[data-page="rewards"] .reward-status.cancelled{background:#f1f3f7;color:#5f6b7c}
#app>[data-page="rewards"] .review-note{min-height:58px;margin:6px 0 0;font-size:12px;max-width:260px}
#app>[data-page="rewards"] .reward-actions{display:flex;gap:6px;flex-wrap:wrap;justify-content:flex-end}
#app>[data-page="rewards"] .reward-actions button{min-height:34px;font-size:11px;padding:0 10px}
`;
document.head.appendChild(style);
const nav=document.querySelector("#app nav");
if(!nav||$("rewards-page"))return;
const tab=document.createElement("button");
tab.type="button";tab.dataset.tab="rewards";tab.textContent="Retraits";
nav.appendChild(tab);
const section=document.createElement("section");
section.id="rewards-page";
section.dataset.page="rewards";
section.hidden=true;
section.innerHTML=`
 <div class="card reward-hero">
  <h2>Retraits · mode simulation</h2>
  <p>Suivez une demande de récompense virtuelle à titre de démonstration. Aucun argent réel n'est disponible ou versé.</p>
 </div>
 <div class="card">
  <h2>Créer une demande de test</h2>
  <p class="small muted">Seuil de démonstration : 50 points. Les points restent virtuels, ne sont pas convertis en monnaie et ne sont pas débités.</p>
  <div class="row"><span class="muted">Solde de points virtuels</span><b id="reward-points">—</b></div>
  <form class="reward-form" id="reward-form">
   <label for="reward-amount">Nombre de points à examiner</label>
   <input id="reward-amount" type="number" min="50" max="500000" step="1" value="50" required>
   <button class="primary" id="reward-submit" type="submit">Envoyer une demande de test</button>
  </form>
  <div class="reward-notice" style="margin-top:14px">Important : une demande acceptée signifie uniquement « acceptée en test ». Elle ne déclenche aucun paiement, transfert, retrait ou échange.</div>
 </div>
 <div class="card">
  <div class="row"><h2>Historique des demandes</h2><button type="button" id="reward-refresh">Actualiser</button></div>
  <div id="reward-history" class="muted small">Chargement…</div>
 </div>`;
document.querySelector("#app").insertBefore(section,nav);
function showPage(){
 document.querySelectorAll("#app [data-page]").forEach(p=>p.hidden=p!==section);
 document.querySelectorAll("#app [data-tab]").forEach(b=>b.classList.toggle("on",b===tab));
 load();
}
tab.addEventListener("click",showPage);
const statusLabel=s=>({pending:"En attente",accepted_test:"Acceptée en test",rejected:"Refusée",cancelled:"Annulée"}[s]||"Inconnue");
const date=v=>new Intl.DateTimeFormat("fr-FR",{dateStyle:"medium",timeStyle:"short",timeZone:"Africa/Lome"}).format(new Date(v));
async function load(){
 const user=M.user();if(!user)return;
 $("reward-history").textContent="Chargement…";
 try{
  const db=M.db();
  const isAdmin=user.app_metadata?.moneyclick_role==="admin";
  const [balance,rows]=await Promise.all([
   isAdmin?Promise.resolve({data:{points:0},error:null}):db.from("player_stats").select("points").eq("user_id",user.id).single(),
   db.from("virtual_reward_requests").select("id,user_id,points_requested,status,created_at,reviewer_note").order("created_at",{ascending:false}).limit(100)
  ]);
  if(balance.error)throw balance.error;if(rows.error)throw rows.error;
  $("reward-points").textContent=isAdmin?"—":Number(balance.data.points||0).toLocaleString("fr-FR")+" points";
  const list=rows.data||[];
  $("reward-history").innerHTML=list.length?list.map(r=>`
   <article class="item">
    <div>
     <b>${Number(r.points_requested).toLocaleString("fr-FR")} points virtuels</b>
     <div class="small muted">${isAdmin?"Compte "+esc(String(r.user_id).slice(0,8))+" · ":""}${date(r.created_at)}</div>
     ${r.reviewer_note?'<div class="small muted">Note : '+esc(r.reviewer_note)+'</div>':""}
    </div>
    <div style="display:grid;gap:7px;justify-items:end">
     <span class="reward-status ${esc(r.status)}">${statusLabel(r.status)}</span>
     ${isAdmin&&r.status==="pending"?'<textarea class="review-note" id="review-note-'+r.id+'" maxlength="300" placeholder="Note facultative pour le demandeur"></textarea><div class="reward-actions"><button type="button" data-review="accepted_test" data-id="'+r.id+'">Accepter en test</button><button type="button" class="danger" data-review="rejected" data-id="'+r.id+'">Refuser</button></div>':(!isAdmin&&r.status==="pending"&&r.user_id===user.id?'<div class="reward-actions"><button type="button" data-cancel="'+r.id+'">Annuler la demande</button></div>':"")}
    </div>
   </article>`).join(""):'<p class="muted">Aucune demande pour le moment.</p>';
  $("reward-form").hidden=isAdmin;
  if(isAdmin){
   $("reward-history").insertAdjacentHTML("afterbegin",'<p class="reward-notice">Console de revue : les décisions restent purement simulées et ne déclenchent aucun paiement.</p>');
  }
 }catch(e){$("reward-history").textContent="Impossible de charger les demandes : "+(e.message||"erreur");}
}
$("reward-form").addEventListener("submit",async e=>{
 e.preventDefault();
 const user=M.user();if(!user)return;
 const amount=Number($("reward-amount").value);
 if(!Number.isInteger(amount)||amount<50||amount>500000)return M.say("Indique au moins 50 points virtuels.");
 $("reward-submit").disabled=true;
 try{
  const db=M.db();
  const bal=await db.from("player_stats").select("points").eq("user_id",user.id).single();
  if(bal.error)throw bal.error;
  if(amount>Number(bal.data.points||0))throw new Error("Le nombre de points demandé dépasse le solde affiché.");
  const result=await db.from("virtual_reward_requests").insert({user_id:user.id,points_requested:amount}).select("id").single();
  if(result.error)throw result.error;
  M.say("Demande de test enregistrée. Aucun argent ne sera versé.");
  await load();
 }catch(err){M.say(err.message||"La demande n'a pas pu être enregistrée.");}
 finally{$("reward-submit").disabled=false;}
});
$("reward-refresh").addEventListener("click",load);
$("reward-history").addEventListener("click",async e=>{
 const cancel=e.target.closest("[data-cancel]");
 if(cancel){
  if(cancel.disabled)return;
  cancel.disabled=true;
  try{
   const result=await M.db().rpc("cancel_my_virtual_reward_request",{p_request_id:Number(cancel.dataset.cancel)});
   if(result.error)throw result.error;
   if(result.data!==true)throw new Error("Cette demande n'est plus en attente ou ne vous appartient pas.");
   M.say("Demande annulée. Aucun point n'a été débité.");
   await load();
  }catch(err){M.say(err.message||"Annulation impossible.");cancel.disabled=false;}
  return;
 }
 const b=e.target.closest("[data-review]");if(!b)return;
 if(M.user()?.app_metadata?.moneyclick_role!=="admin")return;
 b.disabled=true;
 const note=document.getElementById("review-note-"+b.dataset.id)?.value?.trim()||null;
 try{
  const r=await M.db().rpc("review_virtual_reward_request",{p_request_id:Number(b.dataset.id),p_decision:b.dataset.review,p_note:note});
  if(r.error)throw r.error;
  if(r.data!==true)throw new Error("Cette demande a déjà été traitée.");
  M.say(b.dataset.review==="accepted_test"?"Demande marquée acceptée en test.":"Demande de test refusée.");
  await load();
 }catch(err){M.say(err.message||"Décision impossible.");b.disabled=false;}
});
})();