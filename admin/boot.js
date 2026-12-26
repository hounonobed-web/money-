(()=>{
  const report = (message) => {
    const box = document.getElementById("login-error");
    if (box) box.textContent = message;
  };
  window.addEventListener("error", (event) => {
    if (!event.message) return;
    report("Erreur JavaScript au démarrage : " + event.message + (event.lineno ? " (ligne " + event.lineno + ")" : ""));
  });
  window.addEventListener("unhandledrejection", (event) => {
    const reason = event.reason && event.reason.message ? event.reason.message : String(event.reason || "erreur inconnue");
    report("Erreur de chargement : " + reason);
  });
  const unlock = () => {
    const button = document.getElementById("login-submit");
    if (button && button.disabled && button.textContent.includes("Initialisation")) {
      button.disabled = false;
      button.textContent = "Réessayer la connexion";
      report("Le démarrage sécurisé n'a pas terminé. Un diagnostic automatique est activé ; recharge cette page une fois.");
    }
  };
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", unlock, {once:true});
  else unlock();
})();
