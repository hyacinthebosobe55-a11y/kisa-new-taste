# KISA New Taste

Application web responsive de gestion intégrée pour KISA New Taste.

## Modules
- Tableau de bord et indicateurs
- Produits et stocks
- Production
- Achats et fournisseurs
- Ventes
- Employés, partenaires et investisseurs
- Répartition indicative des gains
- Rapports et exportation JSON

## Démarrage
Ouvrir `index.html` dans un navigateur moderne ou publier le dépôt avec GitHub Pages.

## Données et limites actuelles
Cette première version de démonstration conserve les données dans le stockage local du navigateur (`localStorage`). Elles ne sont donc pas encore synchronisées entre plusieurs appareils ou utilisateurs. Une base Supabase (authentification, tables, règles de sécurité et synchronisation) devra être configurée dans une prochaine étape. Ne placez jamais une clé secrète Supabase dans le code public.

## Publication GitHub Pages
Dans le dépôt, ouvrir **Settings → Pages**, choisir **Deploy from a branch**, sélectionner **main** et le dossier **/(root)**, puis enregistrer.
