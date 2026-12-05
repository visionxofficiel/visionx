import '../models/models.dart';

/// Modules fonctionnels de VisionX.
///
/// Chaque rôle ne reçoit que les modules qui concernent son service.
/// La Direction Générale conserve l'accès complet.
enum AppModule {
  dashboard,
  reports,
  orders,
  pos,
  catalog,
  trainings,
  projects,
  clients,
  cash,
  invoices,
  marketing,
  staff,
  audit,
  settings,
}

extension AppModuleX on AppModule {
  String get label => switch (this) {
    AppModule.dashboard => 'Tableau de bord',
    AppModule.reports => 'Rapports',
    AppModule.orders => 'Commandes',
    AppModule.pos => 'Ventes',
    AppModule.catalog => 'Catalogue & stock',
    AppModule.trainings => 'Formations',
    AppModule.projects => 'Projets',
    AppModule.clients => 'Clients',
    AppModule.cash => 'Caisse & dépenses',
    AppModule.invoices => 'Factures & reçus',
    AppModule.marketing => 'Marketing & réseaux',
    AppModule.staff => 'Personnel',
    AppModule.audit => 'Journal d’activité',
    AppModule.settings => 'Paramètres',
  };
}

/// Modules personnels accessibles à tous les profils.
///
/// Le journal est filtré sur les actions de la personne, et la fiche
/// personnel sur son propre compte. Seul le DG voit l'ensemble.
const _personalModules = <AppModule>{
  AppModule.dashboard,
  AppModule.staff,
  AppModule.audit,
};

extension UserRoleAccess on UserRole {
  /// Modules métier visibles pour ce rôle.
  Set<AppModule> get modules => switch (this) {
    UserRole.dg => AppModule.values.toSet(),
    UserRole.caissier => {
      ..._personalModules,
      AppModule.reports,
      AppModule.orders,
      AppModule.pos,
      AppModule.catalog,
      AppModule.clients,
      AppModule.cash,
      AppModule.invoices,
    },
    UserRole.chefTravaux => {
      ..._personalModules,
      AppModule.reports,
      AppModule.orders,
      AppModule.catalog,
      AppModule.projects,
      AppModule.clients,
      AppModule.invoices,
      AppModule.marketing,
    },
    UserRole.secretaire => {
      ..._personalModules,
      AppModule.reports,
      AppModule.orders,
      AppModule.clients,
      AppModule.trainings,
      AppModule.invoices,
    },
    UserRole.porteParole => {
      ..._personalModules,
      AppModule.reports,
      AppModule.projects,
      AppModule.clients,
      AppModule.marketing,
    },
    UserRole.formateur => {
      ..._personalModules,
      AppModule.trainings,
      AppModule.clients,
    },
    UserRole.technicien => {
      ..._personalModules,
      AppModule.orders,
      AppModule.catalog,
    },
    UserRole.vendeur => {
      ..._personalModules,
      AppModule.reports,
      AppModule.pos,
      AppModule.catalog,
      AppModule.clients,
      AppModule.invoices,
    },
    UserRole.autre => {..._personalModules},
  };

  /// Résumé lisible des modules, utilisé dans la fiche personnel.
  String get accessSummary => modules
      .where((module) => module != AppModule.dashboard)
      .map((module) => module.label)
      .join(' • ');
}
