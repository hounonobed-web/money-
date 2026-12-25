# MoneyClick Admin

Console d'administration séparée, déployée depuis le dossier `admin/` du dépôt MoneyClick.

- Authentification Supabase existante.
- Vérification stricte de `app_metadata.moneyclick_role === admin`.
- Opérations privilégiées exécutées par des fonctions SQL qui revérifient le rôle côté serveur.
- Aucune clé service-role dans le navigateur.
- Le module d'identité est volontairement désactivé dans cette première version : aucune pièce n'est collectée.

Déploiement Vercel : projet distinct, Root Directory `admin/`, dépôt `hounonobed-web/money-`.
