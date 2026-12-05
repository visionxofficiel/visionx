# VisionX — application de gestion

VisionX est un logiciel de gestion complet pour un centre multiservices : impression, photocopie, saisie, formations, développement web et mobile, vente d’ordinateurs et accessoires.

L’application est écrite en Flutter. Elle fonctionne sur **Web/Chrome, Android, Windows, Linux (Ubuntu) et iOS**. Les données sont conservées localement et peuvent être synchronisées avec **Supabase** lorsque plusieurs appareils doivent partager le même état.

> Le site web VisionX existant reste à la racine du dépôt. Cette application Flutter se trouve uniquement dans `app/`.

## Démarrage

Prérequis : Flutter stable 3.44.4 (SDK Dart inclus).

```bash
cd app
flutter pub get
flutter run -d chrome
```

Commandes de compilation locales :

```bash
flutter build apk --release
flutter build apk --release --split-per-abi
flutter build web --release
flutter build windows --release
flutter build linux --release
flutter build ios --release --no-codesign
```

Le workflow `.github/workflows/visionx-app.yml` à la racine du dépôt exécute automatiquement :

1. `flutter pub get`, `flutter analyze`, `flutter test` ;
2. les builds APK Android, Web, Windows, Linux et iOS ;
3. le déploiement du site et de l’application Web sur GitHub Pages ;
4. la publication d’une release `visionx-latest` contenant toutes les archives.

## Comptes fournis

Les comptes suivants sont créés automatiquement au premier lancement :

| Identifiant | Rôle | Mot de passe | Email cloud Supabase |
|---|---|---|---|
| `dg` | Directeur Général | `visionx` | `dg@visionx.app` |
| `caisse` | Caissier | `visionx` | `caisse@visionx.app` |
| `travaux` | Chef des travaux | `visionx` | `travaux@visionx.app` |
| `secretariat` | Secrétaire permanent | `visionx` | `secretariat@visionx.app` |
| `communication` | Porte-parole | `visionx` | `communication@visionx.app` |

Chaque rôle ne voit que les modules de son service. Le DG conserve la vue complète ; les autres profils accèdent à leur fiche personnel et au journal de leurs propres actions. Les mots de passe doivent être modifiés dans **Personnel** après la prise en main.

| Rôle | Modules accessibles |
|---|---|
| Directeur Général | Tous les modules, toutes les données et tous les journaux |
| Caissier | Tableau de bord, rapports, commandes, point de vente, catalogue, clients, caisse, factures, audit personnel, fiche personnel |
| Chef des travaux | Tableau de bord, rapports, commandes, catalogue, projets, clients, factures, marketing, audit personnel, fiche personnel |
| Secrétaire permanent | Tableau de bord, rapports, commandes, clients, formations, factures, audit personnel, fiche personnel |
| Porte-parole | Tableau de bord, rapports, projets, clients, marketing, audit personnel, fiche personnel |
| Formateur | Tableau de bord, formations, clients, audit personnel, fiche personnel |
| Technicien | Tableau de bord, commandes, catalogue, audit personnel, fiche personnel |
| Vendeur | Tableau de bord, rapports, point de vente, catalogue, clients, factures, audit personnel, fiche personnel |
| Autre | Tableau de bord, audit personnel, fiche personnel |

## Modules

- **Tableau de bord** : indicateurs du jour, actions rapides, commandes en cours, alertes stock, projets et activité récente.
- **Rapports & analyses** : recettes, dépenses, bénéfice, panier moyen, répartition par activité, moyen de paiement, catégorie de dépense, top prestations et produits ; export PDF.
- **Commandes** : devis et commandes multi-lignes, statuts, priorités, échéances, modification, suppression contrôlée, facture et encaissements.
- **Point de vente** : panier, remise, vente, stock décrémenté automatiquement, reçu PDF, annulation avec motif.
- **Catalogue & stock** : prestations, produits, seuils d’alerte, mouvements de stock, ajustements et archivage.
- **Formations** : sessions, formateurs, capacité, apprenants, frais, paiements, factures d’inscription et fiches PDF.
- **Projets numériques** : sites web, applications, logiciels, budget, statut, tâches, paiements et facturation.
- **Clients** : fiches clients, contacts, type, notes, activité et suppression protégée.
- **Caisse & dépenses** : encaissements, moyens de paiement, dépenses justifiées, clôture journalière, écart de caisse et rapports PDF.
- **Factures** : factures générées depuis chaque activité, suivi des soldes, génération groupée des factures manquantes, impression PDF et encaissement.
- **Marketing & communication** : comptes et pages sociales, publications planifiées, campagnes, moyens de communication et indicateurs de présence. Accès réservé au DG, au Chef des travaux et au Porte-parole.
- **Personnel** : comptes, rôles, activation/suspension, réinitialisation des mots de passe ; le DG gère toute l’équipe, chaque personne peut modifier sa propre fiche. Suppression impossible sur son propre compte.
- **Journal d’audit** : qui a fait quoi et quand ; recherche, filtres par module/utilisateur/période, détail des entrées et export PDF. Hors DG, seules les actions de la personne connectée sont visibles.
- **Paramètres** : identité de l’entreprise, devise CDF/USD/EUR, taux de change, thème, démonstration, sauvegarde/restauration JSON, synchronisation Supabase et réinitialisations.

## Règles métier

- **Traçabilité** : chaque création, modification, paiement, annulation ou suppression ajoute une entrée au journal avec l’utilisateur connecté, la date et le détail de l’action.
- **Cloisonnement des accès** : chaque rôle ne voit que les modules de son service ; le DG voit tout. Les données métier restent partagées à l’intérieur d’un même service.
- **Suppressions sensibles** : refusées si une activité (paiement, facture, vente, inscription, mouvement de stock) en dépend ; sinon confirmation obligatoire et motif enregistré.
- **Paiements** : les montants libres ne sont autorisés que pour la source `Divers`. Pour une commande, une vente, une formation ou un projet, le montant est plafonné au solde restant.
- **Factures** : une seule facture active par source, synchronisée avec les modifications de la commande et annulée avec elle.
- **Devise** : CDF par défaut, avec équivalent USD calculé à partir d’un taux configurable (2 800 FC pour 1 USD au départ).
- **Caisse** : la clôture fige le fond, les recettes espèces, les dépenses, le montant théorique, le montant compté et l’écart.

## Base de données Supabase

Le projet Supabase utilisé est `https://soqpwqgrepliyvsxitrc.supabase.co` avec la clé publishable fournie. La clé est intégrée au client ; la protection des données est assurée par **Supabase Auth** et les politiques **RLS**.

### Installation en une fois

1. Ouvrir le tableau de bord Supabase du projet.
2. Ouvrir **SQL Editor** puis **New query**.
3. Copier le contenu de [`supabase/setup.sql`](../supabase/setup.sql) et l’exécuter.
4. Vérifier que la requête finale renvoie `5` membres et `1` état.

Le script crée :

- `public.visionx_state` : une ligne `main` contenant l’état complet au format JSON ;
- `public.visionx_members` : l’allowlist des comptes autorisés ;
- les politiques RLS : seuls les membres authentifiés peuvent lire et écrire l’état ;
- les cinq comptes Auth avec le mot de passe `visionx` (les comptes existants ne sont pas écrasés).

### Connexion dans l’application

Dans **Paramètres → Base de données Supabase** :

- l’application tente automatiquement de connecter le compte qui vient de se connecter localement (`<identifiant>@visionx.app`) ;
- si besoin, utiliser **Connecter** et saisir l’email Supabase et le mot de passe ;
- **Synchroniser maintenant** force une comparaison entre l’état local et l’état cloud ;
- **Déconnecter** repasse en mode local.

La règle de convergence est la suivante : l’horodatage le plus récent gagne. Si le cloud est vide, l’état local est envoyé. Chaque modification métier déclenche une synchronisation différée. Le bouton de nuage dans la barre latérale indique l’état courant.

### Comptes supplémentaires

Un nouveau compte créé dans **Personnel** existe d’abord en local. Pour lui donner accès au cloud, ajouter son email `<identifiant>@visionx.app` dans `auth.users` et dans `public.visionx_members` via le tableau de bord Supabase. Le script [`supabase/setup.sql`](../supabase/setup.sql) peut être adapté pour automatiser cette opération.

### Sécurité

- La clé publishable est publique par conception ; ce sont les politiques RLS qui autorisent ou refusent l’accès.
- Ne placez **jamais** une clé secrète (`service_role`) dans le code ou dans le dépôt.
- Lorsqu’un utilisateur change son propre mot de passe dans **Personnel**, le mot de passe Supabase est mis à jour si une session cloud est active. Si le changement a lieu hors ligne, reconnectez le compte cloud après le retour du réseau.

### Personnalisation

Les valeurs Supabase peuvent être remplacées à la compilation :

```bash
flutter build web --release \
  --dart-define=SUPABASE_URL=https://xxx.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
```

## Identité visuelle

Le logo officiel fourni par la Direction est décliné dans trois fichiers sous `assets/` :

- `visionx-logo.png` : logo complet, fond nuit ;
- `visionx-mark.png` : marque X seule, utilisée dans la connexion et la barre latérale ;
- `visionx-wordmark.png` : signature et baseline.

Les couleurs de l’interface reprennent la palette du logo : bleu électrique `#0060F0`, bleu profond `#0030A0`, cyan `#00A3FF` et fond nuit `#02050C`. Les icônes Android, iOS, macOS, Windows et Web sont générées à partir de la marque.

## Architecture

```text
app/
├── lib/
│   ├── core/
│   │   ├── access.dart           # Matrice rôles → modules
│   │   ├── formatters.dart       # Dates, nombres et devises
│   │   ├── security.dart         # Hachage SHA-256 salé des mots de passe
│   │   ├── supabase_config.dart  # URL, clé et mapping des emails cloud
│   │   └── theme.dart            # Thèmes clair et sombre
│   ├── data/
│   │   ├── app_store.dart        # État, règles métier, persistance, audit et synchro
│   │   ├── cloud_sync.dart       # Passerelle Supabase Auth + PostgREST
│   │   └── seed_data.dart        # Comptes, catalogue, produits et formations
│   ├── models/
│   │   └── models.dart           # Modèles, enums et sérialisation JSON
│   ├── pages/                    # 14 écrans métier
│   ├── services/
│   │   └── pdf_service.dart      # Factures, reçus, bons et rapports PDF
│   ├── widgets/
│   │   ├── app_shell.dart        # Navigation responsive et état cloud
│   │   ├── common.dart           # Cartes, champs, tableaux et dialogues
│   │   ├── forms.dart            # Grilles de formulaire, dates et motifs
│   │   └── payment_dialog.dart   # Encaissement et reçu
│   └── main.dart
├── test/
│   └── app_store_test.dart       # 17 tests métier
├── android/ ios/ linux/ macos/ web/ windows/
└── pubspec.yaml
```

La persistance locale utilise `shared_preferences`. Les PDF sont générés en mémoire avec `pdf` et ouverts via `printing`, ce qui fonctionne sur mobile sans écrire de fichier temporaire.

## Tests

```bash
flutter test
```

Les 17 tests couvrent l’authentification, le journal d’audit, le cloisonnement des modules par rôle, la fiche personnel, le marketing, les commandes et paiements, la limitation des montants, les factures, le stock et les ventes, les annulations, la clôture de caisse, la sauvegarde/restauration, la démonstration et la réinitialisation.

## Sauvegarde

Utilisez **Paramètres → Données & sauvegarde → Exporter** pour copier une sauvegarde JSON complète. Conservez cette copie hors de l’appareil. La restauration remplace toutes les données, puis les synchronise avec le cloud si une session Supabase est active.

La démonstration peut être chargée une seule fois depuis **Paramètres**. Pour repartir de zéro sans perdre les comptes et le catalogue, utilisez **Réinitialiser les opérations**. La **réinitialisation totale** restaure le contenu d’origine.

## iOS

Le build iOS généré par la CI est **non signé** (`--no-codesign`) : il vérifie que l’application compile pour iPhone mais ne peut pas être installé directement sur un appareil. Pour distribuer sur l’App Store ou via TestFlight, il faut un compte Apple Developer et signer l’archive avec Xcode (ou ajouter les secrets de signature au workflow).
