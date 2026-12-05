# VisionX

Site web officiel VisionX et application de gestion multiservices (Flutter).

- **Site en ligne** : https://visionxofficiel.github.io/visionx/
- **Application Web** : https://visionxofficiel.github.io/visionx/app/
- **Téléchargements** : https://github.com/visionxofficiel/visionx/releases/tag/visionx-latest

## Contenu du dépôt

- **Site web** : `index.html`, `style.css`, `script.js`, `assets/` — publié à la racine de GitHub Pages.
- **Application de gestion** : `app/` — logiciel Flutter (impression, commandes, caisse, factures, formations, projets, stock, marketing, audit). Voir [`app/README.md`](app/README.md).
- **Identité visuelle** : `app/assets/visionx-logo.png`, `visionx-mark.png` et `visionx-wordmark.png` — logo officiel et déclinaisons utilisées par l’interface et les icônes.
- **Base de données** : `supabase/setup.sql` — script d’initialisation de la base Supabase (tables, RLS, comptes cloud).

## GitHub Pages

Le site statique est servi à la racine et l’application Flutter est servie sous `/app/`. Le déploiement est effectué par GitHub Actions avec `actions/deploy-pages`. Le dépôt doit être **public** (ou disposer de GitHub Pages pour dépôt privé) et la source Pages doit être réglée sur **GitHub Actions** dans **Settings → Pages**. Sans cette activation, les applications sont tout de même compilées et la release `visionx-latest` est publiée, mais le site n’est pas déployé.

## Compilation multiplateforme

Le workflow `.github/workflows/visionx-app.yml` exécute, à chaque poussée sur `main` :

1. `flutter analyze` et `flutter test` ;
2. build des APK Android (universel + un par architecture) ;
3. build Web avec publication sur GitHub Pages ;
4. build Windows (archive `.zip`) ;
5. build Linux Ubuntu (archive `.tar.gz`) ;
6. build iOS non signée (archive `.zip`) ;
7. création de la release `visionx-latest` contenant toutes les archives.

Flutter est épinglé à la version **3.44.4** pour garantir des builds reproductibles.

## Comptes VisionX App

Voir [`app/README.md`](app/README.md) pour les comptes par défaut, la configuration Supabase et les commandes Flutter.

## Dépôt

Dépôt officiel : https://github.com/visionxofficiel/visionx
