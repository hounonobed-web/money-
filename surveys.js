(()=>{
"use strict";
const M=window.MC;
const nav=document.querySelector("#app nav");
if(!M||!nav)return;
// Clé publique de l'application TheoremReach (jamais la clé secrète).
const API_KEY="1731141036c54f7296ac78a1d86d";
const tab=document.createElement("button");
tab.type="button";tab.dataset.tab="surveys";tab.textContent="Sondages";
nav.appendChild(tab);
const section=document.createElement("section");
section.dataset.page="surveys";section.hidden=true;
section.innerHTML=`<div class="card">
 <h2>Sondages · mode test</h2>
 <p>Les sondages sont fournis par TheoremReach, qui reçoit l'identifiant de votre compte. Leur disponibilité dépend de votre pays et de votre profil.</p>
 <p class="small muted">Les points restent virtuels, sans valeur en argent. Ils sont ajoutés après confirmation et retirés si un sondage est annulé.</p>
 <button class="primary" type="button" id="survey-open">Ouvrir les sondages</button>
 <button class="wide" type="button" id="survey-refresh">Actualiser mes points</button>
</div>`;
document.querySelector("#app").insertBefore(section,nav);
tab.addEventListener("click",()=>{
 document.querySelectorAll("#app [data-page]").forEach(p=>p.hidden=p!==section);
 document.querySelectorAll("#app [data-tab]").forEach(b=>b.classList.toggle("on",b===tab));
});
section.querySelector("#survey-open").addEventListener("click",()=>{
 const user=M.user();if(!user)return;
 const q=new URLSearchParams({api_key:API_KEY,user_id:user.id,transaction_id:crypto.randomUUID()});
 window.open("https://theoremreach.com/respondent_entry/direct?"+q,"_blank","noopener");
});
section.querySelector("#survey-refresh").addEventListener("click",()=>M.once(M.refresh));
})();
