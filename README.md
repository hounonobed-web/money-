# MoneyClick

MoneyClick est un prototype web mobile-first de progression ludique, avec une interface noir et or.

## Fonctionnalités
- Interface en français, anglais, espagnol et portugais.
- Six paliers de démonstration et six clics par palier.
- Missions, historique et progression sauvegardés localement sur l'appareil.
- Profil local limité à un pseudonyme facultatif.
- Aperçu de tableau de bord, sans privilèges administrateur.
- Icône, manifeste PWA et cache hors ligne.
- Page de confidentialité et page 404.
- Vérifications automatiques de la structure, du manifeste, des fichiers requis et de la syntaxe JavaScript.

## Lancer le site
Ouvrir `index.html` dans un navigateur. Pour l'installation PWA et le mode hors ligne, servir le site en HTTPS (par exemple avec GitHub Pages).

## Publication GitHub Pages
Le workflow `.github/workflows/pages.yml` prépare et déploie le site automatiquement après activation de GitHub Pages.
1. Dans GitHub, ouvrir **Settings → Pages**.
2. Choisir **GitHub Actions** comme source de publication si GitHub le demande.
3. Vérifier que les permissions Actions autorisent le déploiement Pages.
4. Consulter l'onglet **Actions** pour suivre le résultat du workflow.

Le dépôt est actuellement privé. GitHub Pages pour un dépôt privé dépend de l'offre du compte. Pour publier publiquement sans abonnement compatible, il faudra rendre le dépôt public manuellement dans **Settings → General → Danger Zone → Change repository visibility**. Cette action n'est pas effectuée automatiquement.

## Confidentialité et limites
Cette version ne possède aucun compte sécurisé, aucun backend, aucune base de données d'utilisateurs et aucun espace administrateur réel. Le pseudonyme et la progression sont conservés dans le stockage local du navigateur. La version actuelle ne transmet pas ces données à un serveur.

Les points et paliers sont entièrement fictifs, sans valeur monétaire, non échangeables et non retirables. Aucun dépôt, paiement, transfert ou promesse de gain réel n'est proposé. Voir [la politique de confidentialité](./privacy.html).
