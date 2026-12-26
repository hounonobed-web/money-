(()=>{
"use strict";
let api=null, loaded=false, busy=false;
const $=id=>document.getElementById(id);
const labels={pending:"En attente",review:"À examiner",closed:"Clôturé"};
const notes=["Aucune pièce collectée","Parcours de démonstration vérifié","Dossier fictif clôturé"];
const esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
function showError(message){if(api?.toast)api.toast(message);else console.error(message);}
function render(rows){
 const counts={pending:0,review:0,closed:0};rows.forEach(r=>{if(counts[r.status]!==undefined)counts[r.status]++;});
 $("kyc-pending").textContent=counts.pending;$("kyc-review").textContent=counts.review;$("kyc-closed").textContent=counts.closed;
 $("kyc-demo-list").innerHTML=rows.length?'<div class="table-wrap"><table><thead><tr><th>Référence</th><th>Libellé fictif</th><th>Statut</th><th>Note standard</th><th>Action</th></tr></thead><tbody>'+
 rows.map(r=>'<tr><td><b>'+esc(r.case_code)+'</b><div class="subline">DÉMO · aucun profil associé</div></td><td>'+esc(r.demo_label)+'</td><td><select data-kyc-status="'+esc(r.id)+'" aria-label="Statut du dossier '+esc(r.case_code)+'" style="min-height:36px;padding:6px 9px;width:auto"><option value="pending" '+(r.status==="pending"?"selected":"")+'>En attente</option><option value="review" '+(r.status==="review"?"selected":"")+'>À examiner</option><option value="closed" '+(r.status==="closed"?"selected":"")+'>Clôturé</option></select></td><td><select data-kyc-note="'+esc(r.id)+'" aria-label="Note standard '+esc(r.case_code)+'" style="min-height:36px;padding:6px 9px;width:auto">'+notes.map(n=>'<option value="'+esc(n)+'" '+(r.review_note===n?"selected":"")+'>'+esc(n)+'</option>').join("")+'</select></td><td><button class="btn-sm approve" data-kyc-save="'+esc(r.id)+'" type="button">Enregistrer</button></td></tr>').join("")+'</tbody></table></div>':'<div class="empty"><b>Aucun dossier fictif</b>Ajoute un dossier pour tester le parcours.</div>';
}
async function load(){
 if(!api||busy)return;busy=true;
 try{const rows=await api.rpc("admin_kyc_demo_list");render(Array.isArray(rows)?rows:[]);loaded=true;}
 catch(e){showError("Chargement KYC démo impossible : "+(e.message||e));}
 finally{busy=false;}
}
async function add(){
 if(!api||busy)return;const btn=$("kyc-add-demo");btn.disabled=true;
 try{await api.rpc("admin_kyc_demo_create");await load();api.toast("Dossier fictif ajouté. Aucun document n'a été demandé.");}
 catch(e){showError("Création du dossier démo impossible : "+(e.message||e));}
 finally{btn.disabled=false;}
}
async function save(id){
 if(!api||busy)return;
 const status=$("kyc-demo-list").querySelector('[data-kyc-status="'+CSS.escape(id)+'"]')?.value;
 const note=$("kyc-demo-list").querySelector('[data-kyc-note="'+CSS.escape(id)+'"]')?.value;
 const btn=$("kyc-demo-list").querySelector('[data-kyc-save="'+CSS.escape(id)+'"]');if(btn)btn.disabled=true;
 try{const ok=await api.rpc("admin_kyc_demo_update",{p_case_id:id,p_status:status,p_review_note:note});if(!ok)throw new Error("Dossier introuvable ou non modifiable.");await load();api.toast("Statut fictif enregistré dans le journal d'audit.");}
 catch(e){showError("Mise à jour impossible : "+(e.message||e));}
 finally{if(btn)btn.disabled=false;}
}
$("kyc-add-demo")?.addEventListener("click",add);
$("kyc-demo-list")?.addEventListener("click",e=>{const btn=e.target.closest("[data-kyc-save]");if(btn)save(btn.dataset.kycSave);});
window.addEventListener("moneyclick:admin-ready",e=>{api=e.detail;});
window.addEventListener("moneyclick:view",e=>{if(e.detail?.name==="identity")load();});
})();