# VisionX

Site officiel de l’entreprise VisionX, espace public de formation et application de gestion multiservices (Flutter).

- **Site en ligne** : https://visionxofficiel.github.io/visionx/
- **Portfolio VisionX** : https://visionxofficiel.github.io/visionx/portfolio.html
- **Formations & inscription** : https://visionxofficiel.github.io/visionx/formations.html
- **Vérification d’un brevet** : https://visionxofficiel.github.io/visionx/verifier.html
- **Computer Store (boutique ordinateurs)** : https://visionxofficiel.github.io/visionx/boutique/
- **Téléchargements** : https://github.com/visionxofficiel/visionx/releases/tag/visionx-latest
- **Accès interne** : l’application de gestion n’est plus liée depuis le site public ; son URL directe est communiquée uniquement à l’équipe.

## Contenu du dépôt

- **Site public** : `index.html` (site officiel de l’entreprise VisionX : services, réalisations, modules, méthode et contact), `portfolio.html` (portfolio public VisionX), `formations.html` (catalogue et inscription en ligne), `verifier.html` (vérification des brevets), `visionx-public.css` et `assets/`.
- **Application de gestion** : `app/` — logiciel Flutter (commandes, ventes, caisse, factures, stock, formations, brevets, cartes de membre, projets, marketing, audit). Voir [`app/README.md`](app/README.md).
- **Computer Store** : `boutique/` — build Web compilé de la boutique Flutter de VisionX (ordinateurs, PC de bureau, écrans et accessoires). Le site public y renvoie depuis l’accueil, le menu principal et le pied de page.
- **Identité visuelle** : `app/assets/visionx-logo.png`, `visionx-mark.png` et `visionx-wordmark.png` — logo officiel et déclinaisons utilisées par l’interface et les icônes.
- **Base de données** : `supabase/setup.sql` — script d’initialisation complet Supabase (état applicatif, allowlist, catalogue public, demandes d’inscription, registre des brevets, RLS et fonction de vérification). Si la base applicative existe déjà, `supabase/upgrade_public.sql` installe uniquement les tables et fonctions publiques manquantes.

## Pages publiques

| Page | Rôle |
|---|---|
| `index.html` | Site officiel de l’entreprise VisionX : services, réalisations, produits, modules, méthode et contact |
| `portfolio.html` | Portfolio public VisionX : réalisations, produits, modules et méthode |
| `formations.html` | Catalogue public et formulaire d’inscription en ligne |
| `verifier.html` | Vérification d’un brevet par code unique ou QR code |
| `boutique/` | Computer Store — boutique Flutter compilée pour le Web (ordinateurs, écrans, accessoires) |
| `app/` | Application Flutter compilée pour le Web — accès interne non lié depuis le site public (`noindex`) |

Le site et l’application sont servis depuis le même dépôt GitHub Pages. Les pages publiques se connectent à Supabase avec la clé publishable ; les écritures sont limitées par les politiques RLS.

## Formations & brevets

Le parcours complet est intégré à l’application Flutter :

1. le catalogue des formations actives est publié sur le site public ;
2. le candidat dépose une demande d’inscription en ligne ;
3. l’équipe importe la demande dans la formation correspondante ;
4. l’assiduité, la note finale et les observations sont enregistrées ;
5. lorsque la note minimale, la présence minimale et, si activé, le paiement intégral sont remplis, le brevet est délivré ;
6. le brevet reçoit un numéro `VX-BREVET-…`, un code unique, un QR code et une URL de vérification ;
7. la page `verifier.html` affiche le statut du brevet (valide ou révoqué) sans exposer la table complète.

## GitHub Pages

Le site statique est servi à la racine, la boutique Computer Store sous `/boutique/` et l’application Flutter de gestion sous `/app/`. Le déploiement est effectué par GitHub Actions avec `actions/deploy-pages`. Le dépôt doit être **public** (ou disposer de GitHub Pages pour dépôt privé) et la source Pages doit être réglée sur **GitHub Actions** dans **Settings → Pages**. Sans cette activation, les applications sont tout de même compilées et la release `visionx-latest` est publiée, mais le site n’est pas déployé.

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
