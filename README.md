# MoneyClick

MoneyClick est un service web mobile-first de progression, avec une interface noir et or et des points strictement virtuels.

## Fonctionnalités
- Interface en français, anglais, espagnol et portugais.
- 12 paliers de démonstration, avec 25 clics virtuels par palier.
- Barème clair : 10 points fictifs par clic, plus 25 points tous les 25 clics.
- Quatre missions cloud : 25 clics (+15 points), 50 clics (+40), 100 clics (+80) et 300 clics (+120).
- Historique d'activité.
- Classement, séries de jours consécutifs, badges et parrainage (+50 points à la validation du filleul).
- Comptes Supabase avec confirmation d'adresse e-mail et synchronisation de la progression.
- Limitation anti-clics automatisés et validation des missions côté serveur.
- Règles RLS : les profils, statistiques et événements privés ne sont lisibles que par leur propriétaire.
- PWA installable, icône, manifeste et cache hors ligne.
- Page de confidentialité et page 404.
- Vérifications automatiques de la structure et de la syntaxe JavaScript.

- Missions du jour et de la semaine, classements par période, profil, mode clair, export et suppression de compte.
- Administration : statistiques, recherche, suspension, annonces, messages et journal.

## Lancer le site
Ouvrir index.html dans un navigateur. Pour installer la PWA, servir le site en HTTPS.

## Déploiement
Le site est déployé sur Vercel : https://moneyclick-six.vercel.app
Le dépôt GitHub est public : https://github.com/hounonobed-web/money-

## Confidentialité et limites
Les points et paliers sont entièrement fictifs, sans valeur monétaire, non échangeables et non retirables. Aucun dépôt, paiement, transfert ou prix en argent réel n'est proposé.
Les comptes utilisent Supabase Auth. Les données de progression du compte sont stockées dans Supabase et protégées par des politiques d'accès par utilisateur. Un compte est nécessaire pour jouer.

L'envoi des e-mails de confirmation dépend du quota SMTP configuré dans Supabase. Le serveur SMTP intégré a une limite stricte ; un fournisseur SMTP et un domaine d'envoi vérifié seront nécessaires pour une ouverture publique fiable. Ne désactivez pas la confirmation des e-mails pour contourner cette limite.

Voir la politique de confidentialité : ./privacy.html


## Espace MoneyClick Entreprises
- Page de présentation et espace de démonstration : `entreprises.html`.
- Préparation de campagnes, choix d'objectif, zone et volume d'échantillon.
- Brouillons et profil de démonstration enregistrés uniquement dans le navigateur.
- Vue d'ensemble, exemples d'analyses et offres sur devis à finaliser.
- Les chiffres d'exemple sont fictifs ; aucune campagne n'est publiée et aucune entreprise n'est facturée.
- Aucun paiement, retrait, versement ou collecte de coordonnées financières n'est activé.


## Demandes d'intégration commerciale
- Les demandes soumises depuis `entreprises.html` sont enregistrées dans Supabase via la RPC publique `submit_business_integration_request`, avec validation des champs et anti-doublon de courte durée.
- Les demandes ne sont pas directement lisibles par les visiteurs : RLS activée, aucun accès direct aux lignes pour `anon` ou `authenticated`.
- La console d'administration ajoute l'onglet « Demandes entreprises » pour examiner, suivre et annoter les demandes.
- Statuts de suivi : nouvelle, en examen, devis préparé (hors plateforme), refusée, clôturée.
- Les actions de suivi sont limitées au rôle administrateur et journalisées.
- Aucun paiement, encaissement, facture en ligne, dépôt, retrait ou versement n'est activé. Les devis sont préparés et traités hors plateforme par un responsable habilité.
- Les demandes ne collectent pas d'adresse personnelle, de document d'identité ni de coordonnées financières.

 
## Portail client MoneyClick Entreprises
- Les représentants d'organisation se connectent avec leur compte MoneyClick existant.
- L'accès au portail nécessite une adresse e-mail confirmée et un compte approuvé.
- Les demandes créées après connexion sont associées à l'identifiant Auth du compte.
- Les clients consultent uniquement leurs propres demandes via my_business_requests() et une politique RLS de propriété.
- Les champs visibles côté client sont limités aux informations de demande, statut, dates et résumé de prestation.
- Les notes internes, identifiants de réviseur et données de gestion ne sont jamais exposés au portail client.
- Les demandes anonymes antérieures restent non attribuées et visibles uniquement dans la console admin ; aucune attribution automatique n'est faite.
- L'administration peut rédiger un résumé de périmètre/livrables visible par le client. Ce résumé ne contient aucun prix ni donnée financière.
- Les contrats, montants et éventuels encaissements restent hors plateforme et sous la responsabilité d'un adulte habilité.
