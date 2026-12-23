# Staff LSN : mise en ligne avec base de données

Le site tourne sur GitHub Pages. Les comptes et toutes les données (tâches, annonces, staff…)
sont stockés dans **Supabase** (gratuit), donc partagés entre tous les membres du staff.

## Installation (une seule fois, ~10 min)

1. Crée un compte sur https://supabase.com puis **New project** (note le mot de passe de la base, tu n'en auras plus besoin).
2. **Authentication → Providers → Email** : désactive **Confirm email** puis Save.
   (Les pseudos ne sont pas de vrais e-mails, aucun mail n'est envoyé.)
3. **SQL Editor → New query** : colle tout le contenu de `supabase-setup.sql` puis **Run**.
4. **Project Settings → API** : copie
   - **Project URL**
   - la clé **anon public**
5. Dans `index.html`, tout en haut du script, remplace :
   ```js
   const SUPABASE_URL="https://VOTRE-PROJET.supabase.co";
   const SUPABASE_KEY="VOTRE-CLE-ANON";
   ```
   (la clé anon est faite pour être publique ; ne mets **jamais** la clé `service_role`).
6. Ouvre le site et clique sur **Demander un accès** avec ton pseudo :
   **le tout premier compte créé devient Fondateur + Admin automatiquement.**
   Crée-le tout de suite, avant de partager le lien.

## Fonctionnement

- Les autres membres cliquent sur **Demander un accès** ; l'admin les valide dans *Staff* (et choisit leur rôle).
- Chacun se connecte avec son pseudo + mot de passe, depuis n'importe quel appareil.
- Les modifications des uns apparaissent chez les autres en ~8 secondes.
- L'admin voit tous les comptes (statut, dernière activité) dans l'onglet **Comptes**.
- Les mots de passe sont chiffrés par Supabase : personne ne peut les lire, même l'admin.
  Pour en réinitialiser un : Supabase → Authentication → Users.
- Droits : annonces et règlement = admin ; sanctions = modérateurs ; candidatures = recruteurs.
  Ces droits sont vérifiés par la base, pas seulement par la page.
