import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../core/security.dart';
import '../models/models.dart';
import 'cloud_sync.dart';
import 'seed_data.dart';

class ChartPoint {
  const ChartPoint(this.label, this.value);

  final String label;
  final double value;
}

class ServiceStat {
  const ServiceStat({
    required this.name,
    required this.quantity,
    required this.revenue,
  });

  final String name;
  final int quantity;
  final double revenue;
}

class ProductStat {
  const ProductStat({
    required this.name,
    required this.quantity,
    required this.revenue,
    required this.cost,
  });

  final String name;
  final int quantity;
  final double revenue;
  final double cost;

  double get profit => revenue - cost;
}

/// Source de vérité de VisionX : données locales, règles métier et journal.
class AppStore extends ChangeNotifier {
  AppStore._(this._prefs, Map<String, dynamic> data) {
    _apply(data);
  }

  static const dataKey = 'visionx_data_v1';
  static final math.Random _random = math.Random();

  final SharedPreferences _prefs;

  AppSettings settings = AppSettings.defaults();
  List<AppUser> users = [];
  List<Client> clients = [];
  List<ServiceItem> services = [];
  List<Product> products = [];
  List<StockMove> stockMoves = [];
  List<Order> orders = [];
  List<Sale> sales = [];
  List<Payment> payments = [];
  List<Expense> expenses = [];
  List<Training> trainings = [];
  List<Enrollment> enrollments = [];
  List<Project> projects = [];
  List<Invoice> invoices = [];
  List<CashClosure> closures = [];
  List<AuditEntry> audits = [];
  List<SocialAccount> socialAccounts = [];
  List<SocialPost> socialPosts = [];
  List<MarketingCampaign> campaigns = [];
  List<CommunicationChannel> communicationChannels = [];

  AppUser? currentUser;
  Timer? _saveTimer;
  Timer? _cloudTimer;
  bool _cloudPushInFlight = false;
  DateTime _updatedAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? lastCloudSync;
  String? lastCloudError;

  bool get cloudReady => CloudSync.instance.isReady;
  bool get cloudConnected => CloudSync.instance.isAuthenticated;
  String get cloudSuggestedEmail =>
      CloudSync.instance.suggestedEmail(currentUser?.username);
  DateTime? get dataUpdatedAt => _updatedAt;

  // -------------------------------------------------------------------------
  // Chargement & persistance
  // -------------------------------------------------------------------------

  static Future<AppStore> load({bool cloud = true}) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic>? data;
    final raw = prefs.getString(dataKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) data = Map<String, dynamic>.from(decoded);
      } catch (_) {
        data = null;
      }
    }
    final store = AppStore._(prefs, data ?? buildSeedData());
    if (data == null) await store._saveNow(push: false);
    if (cloud) await store._pullOrPushOnStart();
    return store;
  }

  void _apply(Map<String, dynamic> data) {
    settings = data['settings'] is Map
        ? AppSettings.fromJson(
            Map<String, dynamic>.from(data['settings'] as Map),
          )
        : AppSettings.defaults();
    users = _parseList(data['users'], AppUser.fromJson);
    clients = _parseList(data['clients'], Client.fromJson);
    services = _parseList(data['services'], ServiceItem.fromJson);
    products = _parseList(data['products'], Product.fromJson);
    stockMoves = _parseList(data['stockMoves'], StockMove.fromJson);
    orders = _parseList(data['orders'], Order.fromJson);
    sales = _parseList(data['sales'], Sale.fromJson);
    payments = _parseList(data['payments'], Payment.fromJson);
    expenses = _parseList(data['expenses'], Expense.fromJson);
    trainings = _parseList(data['trainings'], Training.fromJson);
    enrollments = _parseList(data['enrollments'], Enrollment.fromJson);
    final existingRegistrations = enrollments
        .map((item) => item.registrationNumber)
        .where((value) => value.trim().isNotEmpty)
        .toList();
    for (var index = 0; index < enrollments.length; index++) {
      if (enrollments[index].registrationNumber.trim().isEmpty) {
        final number = _nextNumber('INS', existingRegistrations);
        existingRegistrations.add(number);
        enrollments[index] = enrollments[index].copyWith(
          registrationNumber: number,
        );
      }
    }
    projects = _parseList(data['projects'], Project.fromJson);
    invoices = _parseList(data['invoices'], Invoice.fromJson);
    closures = _parseList(data['closures'], CashClosure.fromJson);
    audits = _parseList(data['audits'], AuditEntry.fromJson);
    socialAccounts = _parseList(data['socialAccounts'], SocialAccount.fromJson);
    socialPosts = _parseList(data['socialPosts'], SocialPost.fromJson);
    campaigns = _parseList(data['campaigns'], MarketingCampaign.fromJson);
    communicationChannels = _parseList(
      data['communicationChannels'],
      CommunicationChannel.fromJson,
    );
    _updatedAt =
        DateTime.tryParse(data['updatedAt']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    currentUser = null;
    if (users.isEmpty) {
      users = _parseList(buildSeedData()['users'], AppUser.fromJson);
    }
    _ensureStaffDefaults();
  }

  /// Complète les fiches du personnel importées d'une ancienne version avec
  /// un matricule, une fonction et un département exploitables sur les cartes.
  void _ensureStaffDefaults() {
    final used = <String>{};
    for (final user in users) {
      final value = user.matricule.trim().toUpperCase();
      if (value.isNotEmpty) used.add(value);
    }
    for (var index = 0; index < users.length; index++) {
      final user = users[index];
      var updated = user;
      var changed = false;
      if (updated.jobTitle.trim().isEmpty) {
        updated = updated.copyWith(jobTitle: updated.role.defaultJobTitle);
        changed = true;
      }
      if (updated.department.trim().isEmpty) {
        updated = updated.copyWith(department: updated.role.defaultDepartment);
        changed = true;
      }
      if (updated.matricule.trim().isEmpty) {
        final year = updated.createdAt.year;
        var sequence = 1;
        String candidate;
        do {
          candidate = 'VX-$year-${sequence.toString().padLeft(3, '0')}';
          sequence++;
        } while (used.contains(candidate.toUpperCase()));
        used.add(candidate.toUpperCase());
        updated = updated.copyWith(matricule: candidate);
        changed = true;
      }
      if (changed) users[index] = updated;
    }
  }

  List<T> _parseList<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw is! List) return <T>[];
    final result = <T>[];
    for (final item in raw) {
      if (item is Map) {
        result.add(fromJson(Map<String, dynamic>.from(item)));
      }
    }
    return result;
  }

  Map<String, dynamic> _dataMap() => {
    'version': 1,
    'updatedAt': _updatedAt.toUtc().toIso8601String(),
    'settings': settings.toJson(),
    'users': users.map((item) => item.toJson()).toList(),
    'clients': clients.map((item) => item.toJson()).toList(),
    'services': services.map((item) => item.toJson()).toList(),
    'products': products.map((item) => item.toJson()).toList(),
    'stockMoves': stockMoves.map((item) => item.toJson()).toList(),
    'orders': orders.map((item) => item.toJson()).toList(),
    'sales': sales.map((item) => item.toJson()).toList(),
    'payments': payments.map((item) => item.toJson()).toList(),
    'expenses': expenses.map((item) => item.toJson()).toList(),
    'trainings': trainings.map((item) => item.toJson()).toList(),
    'enrollments': enrollments.map((item) => item.toJson()).toList(),
    'projects': projects.map((item) => item.toJson()).toList(),
    'invoices': invoices.map((item) => item.toJson()).toList(),
    'closures': closures.map((item) => item.toJson()).toList(),
    'audits': audits.map((item) => item.toJson()).toList(),
    'socialAccounts': socialAccounts.map((item) => item.toJson()).toList(),
    'socialPosts': socialPosts.map((item) => item.toJson()).toList(),
    'campaigns': campaigns.map((item) => item.toJson()).toList(),
    'communicationChannels': communicationChannels
        .map((item) => item.toJson())
        .toList(),
  };

  Future<void> _saveNow({bool push = true}) async {
    try {
      await _prefs.setString(dataKey, jsonEncode(_dataMap()));
    } catch (_) {
      // Le stockage local peut être indisponible (mode privé, quota, etc.).
    }
    if (push) _scheduleCloudPush();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 220), () {
      _saveNow();
    });
  }

  void _scheduleCloudPush() {
    if (!CloudSync.instance.isAuthenticated) return;
    _cloudTimer?.cancel();
    _cloudTimer = Timer(const Duration(milliseconds: 900), () {
      _pushToCloud();
    });
  }

  Future<void> _pushToCloud() async {
    if (_cloudPushInFlight || !CloudSync.instance.isAuthenticated) return;
    _cloudPushInFlight = true;
    try {
      await CloudSync.instance.pushState(
        data: _dataMap(),
        updatedAt: _updatedAt,
        updatedBy: currentUserName,
      );
      lastCloudSync = CloudSync.instance.lastSync ?? DateTime.now();
      lastCloudError = null;
      unawaited(
        CloudSync.instance.publishTrainingCatalog(
          trainings,
          currency: settings.currency,
        ),
      );
    } catch (error) {
      CloudSync.instance.markError(error);
      lastCloudError = CloudSync.instance.lastError;
    } finally {
      _cloudPushInFlight = false;
      notifyListeners();
    }
  }

  Future<void> _pullOrPushOnStart() async {
    if (!CloudSync.instance.isAuthenticated) return;
    await _syncWithCloud();
  }

  Future<void> _syncWithCloud({String? preserveUsername}) async {
    if (!CloudSync.instance.isAuthenticated) return;
    final username = preserveUsername ?? currentUser?.username;
    final localUser =
        currentUser ??
        users
            .where(
              (user) =>
                  username != null &&
                  user.username.toLowerCase() == username.toLowerCase(),
            )
            .firstOrNull;
    try {
      final remote = await CloudSync.instance.fetchState();
      if (remote == null) {
        await _pushToCloud();
        return;
      }
      final remoteTime = remote.updatedAt;
      if (remoteTime.isAfter(_updatedAt.add(const Duration(seconds: 1)))) {
        _apply(remote.data);
        _updatedAt = remoteTime;
        var changed = false;
        if (username != null) {
          final found = users
              .where(
                (user) => user.username.toLowerCase() == username.toLowerCase(),
              )
              .firstOrNull;
          if (found != null) {
            if (localUser != null &&
                found.passwordHash != localUser.passwordHash) {
              final index = users.indexWhere((user) => user.id == found.id);
              if (index >= 0) {
                users[index] = found.copyWith(
                  passwordHash: localUser.passwordHash,
                );
                currentUser = users[index];
                changed = true;
              }
            } else {
              currentUser = found;
            }
          } else if (localUser != null) {
            users.add(localUser);
            currentUser = localUser;
            changed = true;
          }
        }
        if (changed) _updatedAt = DateTime.now();
        await _prefs.setString(dataKey, jsonEncode(_dataMap()));
        lastCloudSync = DateTime.now();
        lastCloudError = null;
        notifyListeners();
        if (changed) _scheduleCloudPush();
      } else if (_updatedAt.isAfter(
        remoteTime.add(const Duration(seconds: 1)),
      )) {
        await _pushToCloud();
      } else {
        lastCloudSync = DateTime.now();
        lastCloudError = null;
        notifyListeners();
      }
    } catch (error) {
      CloudSync.instance.markError(error);
      lastCloudError = CloudSync.instance.lastError;
      notifyListeners();
    }
  }

  Future<bool> connectCloud(String email, String password) async {
    _requireAdmin();
    final ok = await CloudSync.instance.signIn(
      email: email,
      password: password,
    );
    if (ok) {
      await _syncWithCloud(preserveUsername: currentUser?.username);
    }
    notifyListeners();
    return ok;
  }

  Future<void> disconnectCloud() async {
    _requireAdmin();
    await CloudSync.instance.signOut();
    lastCloudSync = null;
    notifyListeners();
  }

  Future<void> syncCloudNow() async {
    _requireAdmin();
    await _syncWithCloud(preserveUsername: currentUser?.username);
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    await _saveNow();
    _cloudTimer?.cancel();
    await _pushToCloud();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _cloudTimer?.cancel();
    _saveNow();
    super.dispose();
  }

  void _record(String module, String action, String details) {
    audits.insert(
      0,
      AuditEntry(
        id: _id('audit'),
        date: DateTime.now(),
        userId: currentUser?.id ?? 'system',
        userName: currentUser?.name ?? 'Système',
        module: module,
        action: action,
        details: details,
      ),
    );
    if (audits.length > 3000) {
      audits = audits.sublist(0, 3000);
    }
  }

  void _touch({
    bool audit = true,
    String module = 'Système',
    String action = 'Action',
    String details = '',
    bool markUpdated = true,
  }) {
    if (audit) _record(module, action, details);
    if (markUpdated) _updatedAt = DateTime.now();
    notifyListeners();
    _scheduleSave();
  }

  String _id(String prefix) {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final random = _random.nextInt(0xFFFFFF).toRadixString(36);
    return '$prefix-$stamp-$random';
  }

  String _nextNumber(String prefix, Iterable<String> existing) {
    final year = DateTime.now().year;
    var max = 0;
    for (final number in existing) {
      final parts = number.split('-');
      final value = parts.isEmpty ? null : int.tryParse(parts.last);
      if (value != null && value > max) max = value;
    }
    return '$prefix-$year-${(max + 1).toString().padLeft(4, '0')}';
  }

  // -------------------------------------------------------------------------
  // Authentification & comptes
  // -------------------------------------------------------------------------

  bool get isLoggedIn => currentUser != null;

  String get currentUserName => currentUser?.name ?? 'Système';

  // -------------------------------------------------------------------------
  // Droits d'accès par service
  // -------------------------------------------------------------------------

  bool get isAdmin => currentUser?.role == UserRole.dg;

  bool can(AppModule module) =>
      currentUser?.role.modules.contains(module) ?? false;

  void _require(AppModule module) {
    if (!can(module)) {
      throw StateError(
        'Accès refusé : votre profil ne dispose pas du module « ${module.label} ».',
      );
    }
  }

  void _requireAdmin() {
    if (!isAdmin) {
      throw StateError('Action réservée à la Direction Générale.');
    }
  }

  bool _canSeeSource(PaymentSource source) => switch (source) {
    PaymentSource.commande => can(AppModule.orders),
    PaymentSource.vente => can(AppModule.pos),
    PaymentSource.formation => can(AppModule.trainings),
    PaymentSource.projet => can(AppModule.projects),
    PaymentSource.divers => can(AppModule.cash),
  };

  void _requirePayment(PaymentSource source) {
    if (isAdmin || can(AppModule.cash) || can(AppModule.invoices)) return;
    if (_canSeeSource(source)) return;
    throw StateError(
      'Accès refusé : vous ne pouvez pas enregistrer ce type d’encaissement.',
    );
  }

  List<AuditEntry> get visibleAudits {
    final user = currentUser;
    if (user == null) return const [];
    if (isAdmin) return audits;
    return audits
        .where(
          (entry) =>
              entry.userId == user.id ||
              (entry.userId.isEmpty && entry.userName == user.name),
        )
        .toList();
  }

  List<AppUser> get visibleUsers {
    final user = currentUser;
    if (user == null) return const [];
    return isAdmin ? users : [user];
  }

  List<Order> get visibleOrders => can(AppModule.orders) ? orders : const [];

  List<Sale> get visibleSales => can(AppModule.pos) ? sales : const [];

  List<Payment> get visiblePayments {
    if (isAdmin || can(AppModule.cash)) return payments;
    return payments.where((payment) {
      if (payment.sourceType == PaymentSource.divers) return false;
      return _canSeeSource(payment.sourceType);
    }).toList();
  }

  List<Expense> get visibleExpenses =>
      can(AppModule.cash) ? expenses : const [];

  List<Training> get visibleTrainings =>
      can(AppModule.trainings) ? trainings : const [];

  List<Enrollment> get visibleEnrollments =>
      can(AppModule.trainings) ? enrollments : const [];

  List<Project> get visibleProjects =>
      can(AppModule.projects) ? projects : const [];

  List<Invoice> get visibleInvoices {
    if (isAdmin || can(AppModule.cash)) return invoices;
    return invoices.where((invoice) {
      if (invoice.sourceType == PaymentSource.divers) return false;
      return _canSeeSource(invoice.sourceType);
    }).toList();
  }

  List<CashClosure> get visibleClosures =>
      can(AppModule.cash) ? closures : const [];

  List<Client> get visibleClients =>
      can(AppModule.clients) ? clients : const [];

  List<Product> get visibleProducts =>
      can(AppModule.catalog) ? products : const [];

  List<ServiceItem> get visibleServices =>
      can(AppModule.catalog) || can(AppModule.orders) ? services : const [];

  List<StockMove> get visibleStockMoves =>
      can(AppModule.catalog) ? stockMoves : const [];

  List<SocialAccount> get visibleSocialAccounts =>
      can(AppModule.marketing) ? socialAccounts : const [];

  List<SocialPost> get visibleSocialPosts =>
      can(AppModule.marketing) ? socialPosts : const [];

  List<MarketingCampaign> get visibleCampaigns =>
      can(AppModule.marketing) ? campaigns : const [];

  List<CommunicationChannel> get visibleCommunicationChannels =>
      can(AppModule.marketing) ? communicationChannels : const [];

  List<AuditEntry> get sortedVisibleAudits =>
      [...visibleAudits]..sort((a, b) => b.date.compareTo(a.date));

  int get connectedSocialAccounts => visibleSocialAccounts
      .where((account) => account.status == SocialAccountStatus.connecte)
      .length;

  int get totalSocialFollowers => visibleSocialAccounts.fold<int>(
    0,
    (sum, account) => sum + account.followers,
  );

  int get upcomingSocialPostsCount {
    final now = DateTime.now();
    return visibleSocialPosts.where((post) {
      if (post.status == SocialPostStatus.publie ||
          post.status == SocialPostStatus.annule) {
        return false;
      }
      return post.scheduledAt == null || post.scheduledAt!.isAfter(now);
    }).length;
  }

  int get activeCampaignsCount => visibleCampaigns
      .where((campaign) => campaign.status == CampaignStatus.active)
      .length;

  Future<bool> login(String username, String password) async {
    final normalized = username.trim().toLowerCase();
    AppUser? found;
    for (final user in users) {
      if (user.username.toLowerCase() == normalized && user.active) {
        found = user;
        break;
      }
    }
    if (found == null || !verifyPassword(password, found.passwordHash)) {
      return false;
    }
    currentUser = found;
    _touch(
      module: 'Authentification',
      action: 'Connexion',
      details: '${found.name} • ${found.role.label}',
      markUpdated: false,
    );
    _saveTimer?.cancel();
    await _saveNow(push: false);
    if (CloudSync.instance.isReady) {
      unawaited(_connectCloudAfterLogin(found.username, password));
    }
    return true;
  }

  Future<void> _connectCloudAfterLogin(String username, String password) async {
    if (!CloudSync.instance.isReady) return;
    if (!CloudSync.instance.isAuthenticated) {
      final ok = await CloudSync.instance.signInWithUsername(
        username,
        password,
      );
      if (!ok) {
        notifyListeners();
        return;
      }
    }
    await _syncWithCloud(preserveUsername: username);
  }

  Future<void> _syncCloudPassword(String password) async {
    try {
      await CloudSync.instance.updatePassword(password);
    } catch (_) {
      // Le mot de passe local reste valide même si le cloud est indisponible.
    }
  }

  Future<void> logout() async {
    final user = currentUser;
    if (user == null) return;
    _record('Authentification', 'Déconnexion', user.name);
    currentUser = null;
    _saveTimer?.cancel();
    await _saveNow(push: false);
    await _pushToCloud().timeout(const Duration(seconds: 8), onTimeout: () {});
    await CloudSync.instance.signOut();
    notifyListeners();
  }

  bool usernameTaken(String username, {String? exceptId}) {
    final normalized = username.trim().toLowerCase();
    return users.any(
      (user) =>
          user.username.toLowerCase() == normalized && user.id != exceptId,
    );
  }

  AppUser addUser({
    required String name,
    required String username,
    required String password,
    required UserRole role,
    String phone = '',
    String jobTitle = '',
    String department = '',
    String matricule = '',
    String photoData = '',
  }) {
    _requireAdmin();
    if (name.trim().isEmpty) throw StateError('Le nom est obligatoire.');
    if (username.trim().isEmpty) {
      throw StateError('Le nom d’utilisateur est obligatoire.');
    }
    if (usernameTaken(username)) {
      throw StateError('Ce nom d’utilisateur est déjà utilisé.');
    }
    if (password.trim().length < 4) {
      throw StateError('Le mot de passe doit contenir au moins 4 caractères.');
    }
    final normalizedMatricule = matricule.trim().isEmpty
        ? nextMatricule()
        : matricule.trim();
    if (matriculeTaken(normalizedMatricule)) {
      throw StateError('Ce matricule est déjà attribué à un membre.');
    }
    final user = AppUser(
      id: _id('user'),
      name: name.trim(),
      username: username.trim(),
      passwordHash: hashPassword(password),
      role: role,
      phone: phone.trim(),
      jobTitle: jobTitle.trim().isEmpty
          ? role.defaultJobTitle
          : jobTitle.trim(),
      department: department.trim().isEmpty
          ? role.defaultDepartment
          : department.trim(),
      matricule: normalizedMatricule,
      photoData: photoData.trim(),
      createdAt: DateTime.now(),
    );
    users.add(user);
    _touch(
      module: 'Personnel',
      action: 'Création',
      details: '${user.name} • ${user.role.label}',
    );
    return user;
  }

  AppUser updateUser(AppUser user, {String? newPassword}) {
    final index = users.indexWhere((item) => item.id == user.id);
    if (index < 0) throw StateError('Utilisateur introuvable.');
    final existing = users[index];
    if (!isAdmin) {
      final current = currentUser;
      if (current == null || user.id != current.id) {
        throw StateError(
          'Vous ne pouvez modifier que votre propre fiche personnel.',
        );
      }
      if (user.role != existing.role) {
        throw StateError('Vous ne pouvez pas modifier votre rôle.');
      }
      if (user.active != existing.active) {
        throw StateError('Vous ne pouvez pas modifier l’état de votre compte.');
      }
    }
    if (usernameTaken(user.username, exceptId: user.id)) {
      throw StateError('Ce nom d’utilisateur est déjà utilisé.');
    }
    final normalizedMatricule = user.matricule.trim().isEmpty
        ? (existing.matricule.trim().isEmpty
              ? nextMatricule()
              : existing.matricule.trim())
        : user.matricule.trim();
    if (matriculeTaken(normalizedMatricule, exceptId: user.id)) {
      throw StateError('Ce matricule est déjà attribué à un membre.');
    }
    var hash = user.passwordHash;
    if (newPassword != null && newPassword.trim().isNotEmpty) {
      if (newPassword.trim().length < 4) {
        throw StateError(
          'Le mot de passe doit contenir au moins 4 caractères.',
        );
      }
      hash = hashPassword(newPassword);
      if (currentUser?.id == user.id && CloudSync.instance.isAuthenticated) {
        unawaited(_syncCloudPassword(newPassword));
      }
    }
    final updated = user.copyWith(
      passwordHash: hash,
      jobTitle: user.jobTitle.trim().isEmpty
          ? user.role.defaultJobTitle
          : user.jobTitle.trim(),
      department: user.department.trim().isEmpty
          ? user.role.defaultDepartment
          : user.department.trim(),
      matricule: normalizedMatricule,
    );
    users[index] = updated;
    if (currentUser?.id == updated.id) currentUser = updated;
    _touch(
      module: 'Personnel',
      action: 'Modification',
      details: '${updated.name} • ${updated.role.label}',
    );
    return updated;
  }

  bool matriculeTaken(String matricule, {String? exceptId}) {
    final normalized = matricule.trim().toUpperCase();
    if (normalized.isEmpty) return false;
    return users.any(
      (user) =>
          user.matricule.trim().toUpperCase() == normalized &&
          user.id != exceptId,
    );
  }

  /// Prochain matricule libre pour l'année en cours.
  String nextMatricule() {
    final year = DateTime.now().year;
    final prefix = 'VX-$year-';
    var max = 0;
    for (final user in users) {
      final value = user.matricule.trim().toUpperCase();
      if (!value.startsWith(prefix)) continue;
      final sequence = int.tryParse(value.substring(prefix.length));
      if (sequence != null && sequence > max) max = sequence;
    }
    return '$prefix${(max + 1).toString().padLeft(3, '0')}';
  }

  /// Trace la génération d'une carte de membre dans le journal d'audit.
  void logMemberCardGeneration(AppUser user) {
    _requireAdmin();
    _touch(
      module: 'Personnel',
      action: 'Carte de membre',
      details: '${user.name} • ${user.matricule}',
    );
  }

  void setUserActive(String id, bool active) {
    _requireAdmin();
    final index = users.indexWhere((user) => user.id == id);
    if (index < 0) return;
    if (currentUser?.id == id && !active) {
      throw StateError('Vous ne pouvez pas désactiver votre propre compte.');
    }
    if (!active &&
        users[index].active &&
        users.where((user) => user.active).length <= 1) {
      throw StateError('Au moins un compte actif est obligatoire.');
    }
    users[index] = users[index].copyWith(active: active);
    _touch(
      module: 'Personnel',
      action: active ? 'Activation' : 'Désactivation',
      details: users[index].name,
    );
  }

  void deleteUser(String id) {
    _requireAdmin();
    if (currentUser?.id == id) {
      throw StateError('Vous ne pouvez pas supprimer votre propre compte.');
    }
    if (users.length <= 1) {
      throw StateError('Au moins un compte est obligatoire.');
    }
    final user = users.firstWhere(
      (item) => item.id == id,
      orElse: () => throw StateError('Utilisateur introuvable.'),
    );
    users.removeWhere((item) => item.id == id);
    _touch(module: 'Personnel', action: 'Suppression', details: user.name);
  }

  void updateSettings(AppSettings value) {
    _requireAdmin();
    settings = value;
    _touch(
      module: 'Paramètres',
      action: 'Modification',
      details: 'Informations de l’entreprise mises à jour',
    );
  }

  void setThemeMode(String mode) {
    if (!const ['system', 'light', 'dark'].contains(mode)) return;
    settings = settings.copyWith(themeMode: mode);
    _touch(audit: false);
  }

  // -------------------------------------------------------------------------
  // Tri / lecture
  // -------------------------------------------------------------------------

  List<Client> get sortedClients =>
      [...visibleClients]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<ServiceItem> get sortedServices =>
      [...visibleServices]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<Product> get sortedProducts =>
      [...visibleProducts]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<Order> get sortedOrders =>
      [...visibleOrders]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Sale> get sortedSales =>
      [...visibleSales]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Payment> get sortedPayments =>
      [...visiblePayments]..sort((a, b) => b.date.compareTo(a.date));

  List<Expense> get sortedExpenses =>
      [...visibleExpenses]..sort((a, b) => b.date.compareTo(a.date));

  List<Enrollment> get sortedEnrollments =>
      [...visibleEnrollments]
        ..sort((a, b) => b.enrolledAt.compareTo(a.enrolledAt));

  List<Project> get sortedProjects =>
      [...visibleProjects]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Invoice> get sortedInvoices =>
      [...visibleInvoices]..sort((a, b) => b.date.compareTo(a.date));

  List<AuditEntry> get sortedAudits => sortedVisibleAudits;

  List<Training> get sortedTrainings => [...visibleTrainings]
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

  List<SocialAccount> get sortedSocialAccounts =>
      [...visibleSocialAccounts]
        ..sort((a, b) => a.platform.label.compareTo(b.platform.label));

  List<SocialPost> get sortedSocialPosts =>
      [...visibleSocialPosts]..sort((a, b) {
        final left = a.scheduledAt ?? a.createdAt;
        final right = b.scheduledAt ?? b.createdAt;
        return left.compareTo(right);
      });

  List<MarketingCampaign> get sortedCampaigns =>
      [...visibleCampaigns]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<CommunicationChannel> get sortedCommunicationChannels =>
      [...visibleCommunicationChannels]
        ..sort((a, b) => a.type.label.compareTo(b.type.label));

  Client? clientById(String? id) {
    if (id == null) return null;
    for (final client in clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  Product? productById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  Training? trainingById(String id) {
    for (final training in trainings) {
      if (training.id == id) return training;
    }
    return null;
  }

  Project? projectById(String id) {
    for (final project in projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  Order? orderById(String id) {
    for (final order in orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  Sale? saleById(String id) {
    for (final sale in sales) {
      if (sale.id == id) return sale;
    }
    return null;
  }

  Enrollment? enrollmentById(String id) {
    for (final enrollment in enrollments) {
      if (enrollment.id == id) return enrollment;
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Clients
  // -------------------------------------------------------------------------

  Client addClient({
    required String name,
    String phone = '',
    String email = '',
    String address = '',
    ClientType type = ClientType.particulier,
    String notes = '',
  }) {
    _require(AppModule.clients);
    if (name.trim().isEmpty) throw StateError('Le nom du client est requis.');
    final client = Client(
      id: _id('client'),
      name: name.trim(),
      phone: phone.trim(),
      email: email.trim(),
      address: address.trim(),
      type: type,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    clients.insert(0, client);
    _touch(module: 'Clients', action: 'Création', details: client.name);
    return client;
  }

  void updateClient(Client client) {
    _require(AppModule.clients);
    final index = clients.indexWhere((item) => item.id == client.id);
    if (index < 0) throw StateError('Client introuvable.');
    clients[index] = client;
    _touch(module: 'Clients', action: 'Modification', details: client.name);
  }

  bool clientHasActivity(String id) =>
      orders.any((order) => order.clientId == id) ||
      sales.any((sale) => sale.clientId == id) ||
      enrollments.any((enrollment) => enrollment.clientId == id) ||
      projects.any((project) => project.clientId == id) ||
      payments.any((payment) => payment.clientId == id);

  bool deleteClient(String id) {
    _require(AppModule.clients);
    if (clientHasActivity(id)) return false;
    final client = clientById(id);
    if (client == null) return false;
    clients.removeWhere((item) => item.id == id);
    _touch(module: 'Clients', action: 'Suppression', details: client.name);
    return true;
  }

  // -------------------------------------------------------------------------
  // Prestations
  // -------------------------------------------------------------------------

  ServiceItem addService({
    required String name,
    required ServiceCategory category,
    required String unit,
    required double price,
    String description = '',
  }) {
    _require(AppModule.catalog);
    if (name.trim().isEmpty) throw StateError('Le libellé est obligatoire.');
    final service = ServiceItem(
      id: _id('service'),
      name: name.trim(),
      category: category,
      unit: unit.trim().isEmpty ? 'unité' : unit.trim(),
      price: price,
      description: description.trim(),
    );
    services.insert(0, service);
    _touch(
      module: 'Catalogue',
      action: 'Création prestation',
      details: service.name,
    );
    return service;
  }

  void updateService(ServiceItem service) {
    _require(AppModule.catalog);
    final index = services.indexWhere((item) => item.id == service.id);
    if (index < 0) throw StateError('Prestation introuvable.');
    services[index] = service;
    _touch(
      module: 'Catalogue',
      action: 'Modification prestation',
      details: service.name,
    );
  }

  void setServiceActive(String id, bool active) {
    _require(AppModule.catalog);
    final index = services.indexWhere((item) => item.id == id);
    if (index < 0) return;
    services[index] = services[index].copyWith(active: active);
    _touch(
      module: 'Catalogue',
      action: active ? 'Activation prestation' : 'Archivage prestation',
      details: services[index].name,
    );
  }

  bool serviceInUse(String id) =>
      orders.any((order) => order.lines.any((line) => line.serviceId == id));

  bool deleteService(String id) {
    _require(AppModule.catalog);
    if (serviceInUse(id)) return false;
    final service = services
        .where((item) => item.id == id)
        .cast<ServiceItem?>()
        .firstOrNull;
    if (service == null) return false;
    services.removeWhere((item) => item.id == id);
    _touch(
      module: 'Catalogue',
      action: 'Suppression prestation',
      details: service.name,
    );
    return true;
  }

  // -------------------------------------------------------------------------
  // Stock & ventes
  // -------------------------------------------------------------------------

  Product addProduct({
    required String name,
    required ProductCategory category,
    required String unit,
    required double purchasePrice,
    required double price,
    required int stock,
    int alertLevel = 2,
  }) {
    _require(AppModule.catalog);
    if (name.trim().isEmpty) throw StateError('Le nom du produit est requis.');
    if (stock < 0) {
      throw StateError('Le stock initial ne peut pas être négatif.');
    }
    final product = Product(
      id: _id('product'),
      name: name.trim(),
      category: category,
      unit: unit.trim().isEmpty ? 'unité' : unit.trim(),
      purchasePrice: purchasePrice,
      price: price,
      stock: stock,
      alertLevel: alertLevel < 0 ? 0 : alertLevel,
      createdAt: DateTime.now(),
    );
    products.insert(0, product);
    if (stock > 0) {
      _stockMove(product, stock, 'Entrée', 'Stock initial');
    }
    _touch(module: 'Stock', action: 'Création produit', details: product.name);
    return product;
  }

  void updateProduct(Product product) {
    _require(AppModule.catalog);
    final index = products.indexWhere((item) => item.id == product.id);
    if (index < 0) throw StateError('Produit introuvable.');
    final previous = products[index];
    products[index] = product;
    if (product.stock != previous.stock) {
      _stockMove(
        product,
        product.stock - previous.stock,
        'Ajustement',
        'Modification de la fiche produit',
      );
    }
    _touch(
      module: 'Stock',
      action: 'Modification produit',
      details: product.name,
    );
  }

  void setProductActive(String id, bool active) {
    _require(AppModule.catalog);
    final index = products.indexWhere((item) => item.id == id);
    if (index < 0) return;
    products[index] = products[index].copyWith(active: active);
    _touch(
      module: 'Stock',
      action: active ? 'Activation produit' : 'Archivage produit',
      details: products[index].name,
    );
  }

  bool productInUse(String id) =>
      sales.any((sale) => sale.items.any((line) => line.productId == id));

  bool deleteProduct(String id) {
    _require(AppModule.catalog);
    if (productInUse(id)) return false;
    if (stockMoves.any((move) => move.productId == id)) return false;
    final product = products
        .where((item) => item.id == id)
        .cast<Product?>()
        .firstOrNull;
    if (product == null) return false;
    products.removeWhere((item) => item.id == id);
    _touch(
      module: 'Stock',
      action: 'Suppression produit',
      details: product.name,
    );
    return true;
  }

  void _stockMove(
    Product product,
    int quantity,
    String type,
    String reason, {
    DateTime? date,
  }) {
    if (quantity == 0) return;
    stockMoves.insert(
      0,
      StockMove(
        id: _id('move'),
        productId: product.id,
        productName: product.name,
        quantity: quantity,
        type: type,
        reason: reason,
        date: date ?? DateTime.now(),
        userName: currentUserName,
      ),
    );
  }

  bool adjustStock({
    required String productId,
    required int delta,
    required String reason,
    String type = 'Ajustement',
  }) {
    _require(AppModule.catalog);
    if (delta == 0) return false;
    final index = products.indexWhere((item) => item.id == productId);
    if (index < 0) return false;
    final product = products[index];
    final newStock = product.stock + delta;
    if (newStock < 0) {
      throw StateError(
        'Stock insuffisant : ${product.stock} ${product.unit}(s) disponible(s).',
      );
    }
    final updated = product.copyWith(stock: newStock);
    products[index] = updated;
    _stockMove(updated, delta, type, reason);
    _touch(
      module: 'Stock',
      action: 'Mouvement',
      details:
          '${product.name} • ${delta > 0 ? '+' : ''}$delta (${product.stock} → $newStock) • $reason',
    );
    return true;
  }

  Sale createSale({
    String? clientId,
    String clientName = 'Client de passage',
    required Map<String, int> quantities,
    required PaymentMethod method,
    double discount = 0,
    String note = '',
  }) {
    _require(AppModule.pos);
    final entries = quantities.entries
        .where((entry) => entry.value > 0)
        .toList();
    if (entries.isEmpty) throw StateError('Le panier est vide.');

    final lines = <SaleLine>[];
    for (final entry in entries) {
      final index = products.indexWhere((item) => item.id == entry.key);
      if (index < 0) throw StateError('Produit introuvable.');
      final product = products[index];
      if (entry.value > product.stock) {
        throw StateError(
          'Stock insuffisant pour ${product.name} (${product.stock} disponible(s)).',
        );
      }
      lines.add(
        SaleLine(
          productId: product.id,
          name: product.name,
          quantity: entry.value,
          unitPrice: product.price,
          purchasePrice: product.purchasePrice,
        ),
      );
    }

    final subtotal = lines.fold<double>(0, (sum, line) => sum + line.total);
    final safeDiscount = discount.clamp(0, subtotal).toDouble();
    final sale = Sale(
      id: _id('sale'),
      number: _nextNumber('VTE', sales.map((item) => item.number)),
      clientId: clientId,
      clientName: clientName.trim().isEmpty ? 'Client de passage' : clientName,
      items: lines,
      method: method,
      discount: safeDiscount,
      seller: currentUserName,
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    sales.insert(0, sale);

    for (final line in lines) {
      final index = products.indexWhere((item) => item.id == line.productId);
      if (index < 0) continue;
      final updated = products[index].copyWith(
        stock: products[index].stock - line.quantity,
      );
      products[index] = updated;
      _stockMove(updated, -line.quantity, 'Vente', 'Vente ${sale.number}');
    }

    if (sale.total > 0) {
      addPayment(
        sourceType: PaymentSource.vente,
        sourceId: sale.id,
        clientId: clientId,
        clientName: sale.clientName,
        label: 'Vente ${sale.number}',
        amount: sale.total,
        method: method,
        note: note,
      );
    }

    _touch(
      module: 'Ventes',
      action: 'Vente',
      details:
          '${sale.number} • ${sale.clientName} • ${formatMoney(sale.total, symbol: settings.currencySymbol)}',
    );
    return sale;
  }

  void cancelSale(String id, {String reason = ''}) {
    _require(AppModule.pos);
    final index = sales.indexWhere((sale) => sale.id == id);
    if (index < 0) throw StateError('Vente introuvable.');
    final sale = sales[index];
    if (sale.cancelled) return;

    for (final line in sale.items) {
      final productIndex = products.indexWhere(
        (item) => item.id == line.productId,
      );
      if (productIndex < 0) continue;
      final updated = products[productIndex].copyWith(
        stock: products[productIndex].stock + line.quantity,
      );
      products[productIndex] = updated;
      _stockMove(
        updated,
        line.quantity,
        'Annulation',
        'Annulation vente ${sale.number}',
      );
    }

    payments.removeWhere(
      (payment) =>
          payment.sourceType == PaymentSource.vente &&
          payment.sourceId == sale.id,
    );
    sales[index] = sale.copyWith(cancelled: true, cancelReason: reason.trim());
    cancelInvoiceFor(PaymentSource.vente, sale.id);
    _touch(
      module: 'Ventes',
      action: 'Annulation',
      details:
          '${sale.number} • ${sale.clientName}${reason.isEmpty ? '' : ' • $reason'}',
    );
  }

  // -------------------------------------------------------------------------
  // Commandes
  // -------------------------------------------------------------------------

  Order createOrder({
    String? clientId,
    required String clientName,
    String clientPhone = '',
    required List<OrderLine> lines,
    OrderStatus status = OrderStatus.enAttente,
    OrderPriority priority = OrderPriority.normale,
    String assignedTo = '',
    DateTime? dueDate,
    String notes = '',
    double discount = 0,
  }) {
    _require(AppModule.orders);
    if (lines.isEmpty) throw StateError('Ajoutez au moins une ligne.');
    final now = DateTime.now();
    final order = Order(
      id: _id('order'),
      number: _nextNumber('CMD', orders.map((item) => item.number)),
      clientId: clientId,
      clientName: clientName.trim().isEmpty ? 'Client de passage' : clientName,
      clientPhone: clientPhone.trim(),
      lines: lines,
      status: status,
      priority: priority,
      assignedTo: assignedTo.trim(),
      dueDate: dueDate,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      discount: discount < 0 ? 0 : discount,
    );
    orders.insert(0, order);
    _touch(
      module: 'Commandes',
      action: 'Création',
      details:
          '${order.number} • ${order.clientName} • ${formatMoney(order.total, symbol: settings.currencySymbol)}',
    );
    return order;
  }

  void updateOrder(Order order) {
    _require(AppModule.orders);
    final index = orders.indexWhere((item) => item.id == order.id);
    if (index < 0) throw StateError('Commande introuvable.');
    final updated = order.copyWith(updatedAt: DateTime.now());
    orders[index] = updated;
    _syncOrderInvoice(updated);
    if (updated.status == OrderStatus.annule) {
      cancelInvoiceFor(PaymentSource.commande, updated.id);
    } else {
      reactivateInvoiceFor(PaymentSource.commande, updated.id);
    }
    _touch(
      module: 'Commandes',
      action: 'Modification',
      details: '${updated.number} • ${updated.clientName}',
    );
  }

  void setOrderStatus(String id, OrderStatus status) {
    _require(AppModule.orders);
    final index = orders.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final order = orders[index];
    orders[index] = order.copyWith(status: status, updatedAt: DateTime.now());
    if (status == OrderStatus.annule) {
      cancelInvoiceFor(PaymentSource.commande, id);
    } else {
      reactivateInvoiceFor(PaymentSource.commande, id);
    }
    _touch(
      module: 'Commandes',
      action: 'Changement de statut',
      details: '${order.number} • ${order.status.label} → ${status.label}',
    );
  }

  bool deleteOrder(String id) {
    _require(AppModule.orders);
    if (paidFor(PaymentSource.commande, id) > 0) return false;
    if (invoiceFor(PaymentSource.commande, id) != null) return false;
    final order = orderById(id);
    if (order == null) return false;
    orders.removeWhere((item) => item.id == id);
    _touch(module: 'Commandes', action: 'Suppression', details: order.number);
    return true;
  }

  // -------------------------------------------------------------------------
  // Paiements & dépenses
  // -------------------------------------------------------------------------

  double paidFor(PaymentSource type, String sourceId) => payments
      .where(
        (payment) => payment.sourceType == type && payment.sourceId == sourceId,
      )
      .fold<double>(0, (sum, payment) => sum + payment.amount);

  double remainingFor(PaymentSource type, String sourceId) {
    switch (type) {
      case PaymentSource.commande:
        final order = orderById(sourceId);
        if (order == null || order.status == OrderStatus.annule) return 0;
        return math.max(0, order.total - paidFor(type, sourceId)).toDouble();
      case PaymentSource.vente:
        final sale = saleById(sourceId);
        if (sale == null || sale.cancelled) return 0;
        return math.max(0, sale.total - paidFor(type, sourceId)).toDouble();
      case PaymentSource.formation:
        final enrollment = enrollmentById(sourceId);
        if (enrollment == null) return 0;
        return math.max(0, enrollment.fee - paidFor(type, sourceId)).toDouble();
      case PaymentSource.projet:
        final project = projectById(sourceId);
        if (project == null || project.status == ProjectStatus.annule) return 0;
        return math.max(0, project.budget - paidFor(type, sourceId)).toDouble();
      case PaymentSource.divers:
        return double.infinity;
    }
  }

  Payment addPayment({
    required PaymentSource sourceType,
    String? sourceId,
    String? clientId,
    String clientName = '',
    required String label,
    required double amount,
    required PaymentMethod method,
    String note = '',
  }) {
    _requirePayment(sourceType);
    if (amount <= 0) {
      throw StateError('Le montant doit être supérieur à zéro.');
    }
    if (sourceType != PaymentSource.divers) {
      if (sourceId == null || sourceId.isEmpty) {
        throw StateError('Source de paiement manquante.');
      }
      final remaining = remainingFor(sourceType, sourceId);
      if (remaining <= 0.009) {
        throw StateError('Cette source est déjà entièrement réglée.');
      }
      if (amount > remaining + 0.5) {
        throw StateError(
          'Le montant dépasse le solde restant de ${formatMoney(remaining, symbol: settings.currencySymbol)}.',
        );
      }
    }

    var resolvedClient = clientName.trim();
    if (resolvedClient.isEmpty) {
      if (sourceType == PaymentSource.commande && sourceId != null) {
        resolvedClient = orderById(sourceId)?.clientName ?? '';
      } else if (sourceType == PaymentSource.vente && sourceId != null) {
        resolvedClient = saleById(sourceId)?.clientName ?? '';
      } else if (sourceType == PaymentSource.formation && sourceId != null) {
        resolvedClient = enrollmentById(sourceId)?.studentName ?? '';
      } else if (sourceType == PaymentSource.projet && sourceId != null) {
        resolvedClient = projectById(sourceId)?.clientName ?? '';
      }
    }
    if (resolvedClient.isEmpty) resolvedClient = 'Client de passage';

    final payment = Payment(
      id: _id('payment'),
      number: _nextNumber('REC', payments.map((item) => item.number)),
      date: DateTime.now(),
      clientId: clientId,
      clientName: resolvedClient,
      amount: amount,
      method: method,
      sourceType: sourceType,
      sourceId: sourceId,
      label: label.trim().isEmpty ? sourceType.label : label.trim(),
      receivedBy: currentUserName,
      note: note.trim(),
    );
    payments.insert(0, payment);
    _touch(
      module: 'Caisse',
      action: 'Encaissement',
      details:
          '${payment.number} • ${payment.clientName} • ${formatMoney(payment.amount, symbol: settings.currencySymbol)} • ${method.label}',
    );
    return payment;
  }

  void deletePayment(String id, {String reason = ''}) {
    if (!isAdmin && !can(AppModule.cash) && !can(AppModule.invoices)) {
      throw StateError(
        'Accès refusé : annulation d’encaissement non autorisée.',
      );
    }
    final index = payments.indexWhere((payment) => payment.id == id);
    if (index < 0) return;
    final payment = payments[index];
    payments.removeAt(index);
    _touch(
      module: 'Caisse',
      action: 'Annulation encaissement',
      details:
          '${payment.number} • ${payment.clientName} • ${formatMoney(payment.amount, symbol: settings.currencySymbol)}${reason.isEmpty ? '' : ' • $reason'}',
    );
  }

  Expense addExpense({
    required String label,
    required ExpenseCategory category,
    required double amount,
    DateTime? date,
    String note = '',
  }) {
    _require(AppModule.cash);
    if (label.trim().isEmpty) throw StateError('Le libellé est obligatoire.');
    if (amount <= 0) throw StateError('Le montant doit être supérieur à zéro.');
    final expense = Expense(
      id: _id('expense'),
      label: label.trim(),
      category: category,
      amount: amount,
      date: date ?? DateTime.now(),
      paidBy: currentUserName,
      note: note.trim(),
    );
    expenses.insert(0, expense);
    _touch(
      module: 'Caisse',
      action: 'Dépense',
      details:
          '${expense.label} • ${formatMoney(expense.amount, symbol: settings.currencySymbol)}',
    );
    return expense;
  }

  void updateExpense(Expense expense) {
    _require(AppModule.cash);
    final index = expenses.indexWhere((item) => item.id == expense.id);
    if (index < 0) throw StateError('Dépense introuvable.');
    expenses[index] = expense;
    _touch(
      module: 'Caisse',
      action: 'Modification dépense',
      details: expense.label,
    );
  }

  void deleteExpense(String id) {
    _require(AppModule.cash);
    final index = expenses.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final expense = expenses[index];
    expenses.removeAt(index);
    _touch(
      module: 'Caisse',
      action: 'Suppression dépense',
      details:
          '${expense.label} • ${formatMoney(expense.amount, symbol: settings.currencySymbol)}',
    );
  }

  // -------------------------------------------------------------------------
  // Formations
  // -------------------------------------------------------------------------

  List<Enrollment> enrollmentsFor(String trainingId) =>
      enrollments.where((item) => item.trainingId == trainingId).toList();

  int seatsLeft(Training training) => math
      .max(0, training.capacity - enrollmentsFor(training.id).length)
      .toInt();

  Training addTraining({
    required String title,
    required TrainingCategory category,
    String level = '',
    String trainer = '',
    String schedule = '',
    DateTime? startDate,
    DateTime? endDate,
    required double fee,
    int capacity = 20,
    String description = '',
    String certificateTitle = 'Brevet de capacité professionnelle',
    int durationHours = 0,
    String program = '',
    double passMark = 10,
    int attendanceRequired = 80,
    bool requirePaymentForCertificate = true,
    String signatoryName = '',
    String signatoryTitle = 'Directeur Général',
    String trainerTitle = 'Formateur',
    String certificateSection = '',
    String certificateOption = '',
    String certificateCity = '',
    String counterSignatoryName = '',
    String counterSignatoryTitle = 'Responsable Pédagogique',
  }) {
    _require(AppModule.trainings);
    if (title.trim().isEmpty) throw StateError('Le titre est obligatoire.');
    final training = Training(
      id: _id('training'),
      title: title.trim(),
      category: category,
      level: level.trim(),
      trainer: trainer.trim(),
      schedule: schedule.trim(),
      startDate: startDate,
      endDate: endDate,
      fee: fee,
      capacity: capacity <= 0 ? 20 : capacity,
      description: description.trim(),
      certificateTitle: certificateTitle.trim().isEmpty
          ? 'Brevet de capacité professionnelle'
          : certificateTitle.trim(),
      durationHours: durationHours < 0 ? 0 : durationHours,
      program: program.trim(),
      passMark: passMark.clamp(0, 20).toDouble(),
      attendanceRequired: attendanceRequired.clamp(0, 100).toInt(),
      requirePaymentForCertificate: requirePaymentForCertificate,
      signatoryName: signatoryName.trim(),
      signatoryTitle: signatoryTitle.trim().isEmpty
          ? 'Directeur Général'
          : signatoryTitle.trim(),
      trainerTitle: trainerTitle.trim().isEmpty
          ? 'Formateur'
          : trainerTitle.trim(),
      certificateSection: certificateSection.trim(),
      certificateOption: certificateOption.trim(),
      certificateCity: certificateCity.trim(),
      counterSignatoryName: counterSignatoryName.trim(),
      counterSignatoryTitle: counterSignatoryTitle.trim().isEmpty
          ? 'Responsable Pédagogique'
          : counterSignatoryTitle.trim(),
    );
    trainings.insert(0, training);
    _touch(
      module: 'Formations',
      action: 'Création formation',
      details: training.title,
    );
    return training;
  }

  void updateTraining(Training training) {
    _require(AppModule.trainings);
    final index = trainings.indexWhere((item) => item.id == training.id);
    if (index < 0) throw StateError('Formation introuvable.');
    trainings[index] = training;
    for (final enrollment in enrollmentsFor(training.id)) {
      _syncEnrollmentInvoice(enrollment);
    }
    _touch(
      module: 'Formations',
      action: 'Modification formation',
      details: training.title,
    );
  }

  void setTrainingActive(String id, bool active) {
    _require(AppModule.trainings);
    final index = trainings.indexWhere((item) => item.id == id);
    if (index < 0) return;
    trainings[index] = trainings[index].copyWith(active: active);
    _touch(
      module: 'Formations',
      action: active ? 'Activation formation' : 'Archivage formation',
      details: trainings[index].title,
    );
  }

  bool deleteTraining(String id) {
    _require(AppModule.trainings);
    if (enrollments.any((item) => item.trainingId == id)) return false;
    final training = trainingById(id);
    if (training == null) return false;
    trainings.removeWhere((item) => item.id == id);
    _touch(
      module: 'Formations',
      action: 'Suppression formation',
      details: training.title,
    );
    return true;
  }

  Enrollment enrollStudent({
    required String trainingId,
    required String studentName,
    String phone = '',
    String email = '',
    DateTime? birthDate,
    String birthPlace = '',
    Gender? gender,
    String address = '',
    String idNumber = '',
    String photoData = '',
    String? clientId,
    double? fee,
    String note = '',
  }) {
    _require(AppModule.trainings);
    final training = trainingById(trainingId);
    if (training == null) throw StateError('Formation introuvable.');
    if (studentName.trim().isEmpty) {
      throw StateError('Le nom de l’apprenant est obligatoire.');
    }
    if (seatsLeft(training) <= 0) {
      throw StateError('La capacité de cette formation est atteinte.');
    }
    final registrationNumber = _nextNumber(
      'INS',
      enrollments.map((item) => item.registrationNumber),
    );
    final enrollment = Enrollment(
      id: _id('enrollment'),
      trainingId: trainingId,
      clientId: clientId,
      studentName: studentName.trim(),
      phone: phone.trim(),
      email: email.trim(),
      birthDate: birthDate,
      birthPlace: birthPlace.trim(),
      gender: gender,
      address: address.trim(),
      idNumber: idNumber.trim(),
      photoData: photoData.trim(),
      registrationNumber: registrationNumber,
      enrolledAt: DateTime.now(),
      fee: fee ?? training.fee,
      note: note.trim(),
    );
    enrollments.insert(0, enrollment);
    _touch(
      module: 'Formations',
      action: 'Inscription',
      details:
          '${training.title} • ${enrollment.studentName} • $registrationNumber • ${formatMoney(enrollment.fee, symbol: settings.currencySymbol)}',
    );
    return enrollment;
  }

  /// Note de 0 à 20 convertie en mention lisible sur le brevet.
  static String mentionForScore(double score) {
    if (score >= 18) return 'Excellent';
    if (score >= 16) return 'Très bien';
    if (score >= 14) return 'Bien';
    if (score >= 12) return 'Assez bien';
    if (score >= 10) return 'Passable';
    return 'Ajourné';
  }

  /// Conditions restantes à remplir avant de délivrer le brevet.
  /// Retourne `null` lorsque le brevet peut être délivré.
  String? certificateBlocker(Enrollment enrollment) {
    if (enrollment.certificate != null) return null;
    final training = trainingById(enrollment.trainingId);
    if (training == null) return 'Formation introuvable.';
    if (enrollment.status == EnrollmentStatus.abandonne) {
      return 'Inscription abandonnée.';
    }
    final score = enrollment.score;
    if (score == null) return 'Note finale manquante.';
    if (score < training.passMark) {
      return 'Note insuffisante : minimum ${training.passMark.toStringAsFixed(1)}/20.';
    }
    if (enrollment.attendancePercent < training.attendanceRequired) {
      return 'Présence insuffisante : minimum ${training.attendanceRequired} %.';
    }
    if (training.requirePaymentForCertificate) {
      final remaining =
          enrollment.fee - paidFor(PaymentSource.formation, enrollment.id);
      if (remaining > 0.009) {
        return 'Solde restant : ${formatMoney(remaining, symbol: settings.currencySymbol)}.';
      }
    }
    return null;
  }

  bool canIssueCertificate(Enrollment enrollment) =>
      enrollment.certificate == null && certificateBlocker(enrollment) == null;

  TrainingCertificate issueCertificate({
    required String enrollmentId,
    String? mention,
    String? issuedBy,
    DateTime? issuedAt,
  }) {
    _require(AppModule.trainings);
    final index = enrollments.indexWhere((item) => item.id == enrollmentId);
    if (index < 0) throw StateError('Inscription introuvable.');
    final enrollment = enrollments[index];
    if (enrollment.certificate != null) {
      throw StateError('Un brevet a déjà été délivré pour cet apprenant.');
    }
    final training = trainingById(enrollment.trainingId);
    if (training == null) throw StateError('Formation introuvable.');
    final blocker = certificateBlocker(enrollment);
    if (blocker != null) throw StateError(blocker);
    final score = enrollment.score!;
    final number = _nextNumber(
      'VX-BREVET',
      enrollments
          .map((item) => item.certificate?.number ?? '')
          .where((value) => value.trim().isNotEmpty),
    );
    final certificate = TrainingCertificate(
      number: number,
      code: _certificateCode(),
      issuedAt: issuedAt ?? DateTime.now(),
      score: score,
      mention: (mention ?? '').trim().isEmpty
          ? mentionForScore(score)
          : mention!.trim(),
      attendancePercent: enrollment.attendancePercent,
      issuedBy: (issuedBy ?? currentUserName).trim(),
    );
    final updated = enrollment.copyWith(
      status: EnrollmentStatus.certifie,
      certificate: certificate,
    );
    enrollments[index] = updated;
    _touch(
      module: 'Formations',
      action: 'Délivrance brevet',
      details:
          '${enrollment.studentName} • ${training.title} • ${certificate.number} • ${certificate.mention}',
    );
    _publishCertificate(updated, training, certificate);
    return certificate;
  }

  void revokeCertificate(String enrollmentId, {String reason = ''}) {
    _require(AppModule.trainings);
    final index = enrollments.indexWhere((item) => item.id == enrollmentId);
    if (index < 0) throw StateError('Inscription introuvable.');
    final enrollment = enrollments[index];
    final certificate = enrollment.certificate;
    if (certificate == null) throw StateError('Aucun brevet à révoquer.');
    if (certificate.revoked) throw StateError('Ce brevet est déjà révoqué.');
    final training = trainingById(enrollment.trainingId);
    final updatedCertificate = certificate.copyWith(
      revoked: true,
      revokedReason: reason.trim(),
      revokedAt: DateTime.now(),
    );
    final updated = enrollment.copyWith(
      status: EnrollmentStatus.termine,
      certificate: updatedCertificate,
    );
    enrollments[index] = updated;
    _touch(
      module: 'Formations',
      action: 'Révocation brevet',
      details:
          '${enrollment.studentName} • ${certificate.number}${reason.trim().isEmpty ? '' : ' • ${reason.trim()}'}',
    );
    if (training != null) {
      _publishCertificate(updated, training, updatedCertificate);
    }
  }

  TrainingCertificate? certificateByCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    for (final enrollment in visibleEnrollments) {
      final certificate = enrollment.certificate;
      if (certificate != null &&
          certificate.code.trim().toUpperCase() == normalized) {
        return certificate;
      }
    }
    return null;
  }

  void _publishCertificate(
    Enrollment enrollment,
    Training training,
    TrainingCertificate certificate,
  ) {
    if (!cloudConnected) return;
    unawaited(
      CloudSync.instance
          .publishCertificate(
            training: training,
            enrollment: enrollment,
            certificate: certificate,
            publishedBy: currentUserName,
          )
          .catchError((_) {}),
    );
  }

  Future<int> publishCertificatesToCloud() async {
    _require(AppModule.trainings);
    if (!cloudConnected) {
      throw StateError(
        'Connectez d’abord Supabase dans Paramètres → Base de données.',
      );
    }
    var count = 0;
    for (final enrollment in visibleEnrollments) {
      final certificate = enrollment.certificate;
      if (certificate == null) continue;
      final training = trainingById(enrollment.trainingId);
      if (training == null) continue;
      await CloudSync.instance.publishCertificate(
        training: training,
        enrollment: enrollment,
        certificate: certificate,
        publishedBy: currentUserName,
      );
      count++;
    }
    _touch(
      module: 'Formations',
      action: 'Publication registre brevets',
      details: '$count brevet(s) publié(s) en ligne',
    );
    return count;
  }

  Future<List<Map<String, dynamic>>> fetchOnlineRegistrations() async {
    _require(AppModule.trainings);
    if (!cloudConnected) {
      throw StateError(
        'Connectez d’abord Supabase dans Paramètres → Base de données.',
      );
    }
    return CloudSync.instance.fetchRegistrations();
  }

  Future<Enrollment> importOnlineRegistration(
    Map<String, dynamic> request, {
    required String trainingId,
  }) async {
    _require(AppModule.trainings);
    final training = trainingById(trainingId);
    if (training == null) throw StateError('Formation introuvable.');
    final rawGender = request['gender']?.toString().trim().toLowerCase() ?? '';
    final gender = switch (rawGender) {
      'femme' => Gender.femme,
      'homme' => Gender.homme,
      'autre' => Gender.autre,
      _ => null,
    };
    final enrollment = enrollStudent(
      trainingId: trainingId,
      studentName: request['student_name']?.toString() ?? '',
      phone: request['phone']?.toString() ?? '',
      email: request['email']?.toString() ?? '',
      birthDate: DateTime.tryParse(request['birth_date']?.toString() ?? ''),
      birthPlace: request['birth_place']?.toString() ?? '',
      gender: gender,
      address: request['address']?.toString() ?? '',
      idNumber: request['id_number']?.toString() ?? '',
      photoData: request['photo_data']?.toString() ?? '',
      fee: training.fee,
      note: request['message']?.toString() ?? '',
    );
    final requestId = request['id']?.toString() ?? '';
    if (requestId.isNotEmpty) {
      try {
        await CloudSync.instance.updateRegistrationStatus(
          id: requestId,
          status: 'importee',
          processedBy: currentUserName,
        );
      } catch (_) {
        // L'inscription locale reste valide même si le statut distant échoue.
      }
    }
    _touch(
      module: 'Formations',
      action: 'Import demande en ligne',
      details: '${enrollment.studentName} • ${training.title}',
    );
    return enrollment;
  }

  Future<void> ignoreOnlineRegistration(String id) async {
    _require(AppModule.trainings);
    if (id.trim().isEmpty) return;
    await CloudSync.instance.updateRegistrationStatus(
      id: id,
      status: 'ignoree',
      processedBy: currentUserName,
    );
    _touch(
      module: 'Formations',
      action: 'Demande en ligne ignorée',
      details: id,
    );
  }

  String _certificateCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String generate() => List.generate(
      10,
      (_) => alphabet[_random.nextInt(alphabet.length)],
    ).join();
    var code = generate();
    while (enrollments.any(
      (item) => (item.certificate?.code ?? '').toUpperCase() == code,
    )) {
      code = generate();
    }
    return code;
  }

  void updateEnrollment(Enrollment enrollment) {
    _require(AppModule.trainings);
    final index = enrollments.indexWhere((item) => item.id == enrollment.id);
    if (index < 0) throw StateError('Inscription introuvable.');
    enrollments[index] = enrollment;
    _syncEnrollmentInvoice(enrollment);
    _touch(
      module: 'Formations',
      action: 'Modification inscription',
      details: enrollment.studentName,
    );
  }

  bool deleteEnrollment(String id) {
    _require(AppModule.trainings);
    if (paidFor(PaymentSource.formation, id) > 0) return false;
    if (invoiceFor(PaymentSource.formation, id) != null) return false;
    final enrollment = enrollmentById(id);
    if (enrollment == null) return false;
    if (enrollment.certificate != null) return false;
    enrollments.removeWhere((item) => item.id == id);
    _touch(
      module: 'Formations',
      action: 'Suppression inscription',
      details: enrollment.studentName,
    );
    return true;
  }

  // -------------------------------------------------------------------------
  // Projets
  // -------------------------------------------------------------------------

  Project addProject({
    required String name,
    String? clientId,
    required String clientName,
    required ProjectType type,
    String description = '',
    required double budget,
    DateTime? startDate,
    DateTime? deadline,
    ProjectStatus status = ProjectStatus.devis,
    String assignedTo = '',
    List<ProjectTask> tasks = const [],
    String notes = '',
  }) {
    _require(AppModule.projects);
    if (name.trim().isEmpty) throw StateError('Le nom du projet est requis.');
    final project = Project(
      id: _id('project'),
      name: name.trim(),
      clientId: clientId,
      clientName: clientName.trim().isEmpty ? 'Client de passage' : clientName,
      type: type,
      description: description.trim(),
      budget: budget < 0 ? 0 : budget,
      startDate: startDate ?? DateTime.now(),
      deadline: deadline,
      status: status,
      assignedTo: assignedTo.trim(),
      tasks: tasks,
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    projects.insert(0, project);
    _touch(
      module: 'Projets',
      action: 'Création projet',
      details:
          '${project.name} • ${formatMoney(project.budget, symbol: settings.currencySymbol)}',
    );
    return project;
  }

  void updateProject(Project project) {
    _require(AppModule.projects);
    final index = projects.indexWhere((item) => item.id == project.id);
    if (index < 0) throw StateError('Projet introuvable.');
    projects[index] = project;
    _syncProjectInvoice(project);
    if (project.status == ProjectStatus.annule) {
      cancelInvoiceFor(PaymentSource.projet, project.id);
    } else {
      reactivateInvoiceFor(PaymentSource.projet, project.id);
    }
    _touch(
      module: 'Projets',
      action: 'Modification projet',
      details: project.name,
    );
  }

  void setProjectStatus(String id, ProjectStatus status) {
    _require(AppModule.projects);
    final index = projects.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final project = projects[index];
    projects[index] = project.copyWith(status: status);
    if (status == ProjectStatus.annule) {
      cancelInvoiceFor(PaymentSource.projet, id);
    } else {
      reactivateInvoiceFor(PaymentSource.projet, id);
    }
    _touch(
      module: 'Projets',
      action: 'Changement de statut',
      details: '${project.name} • ${project.status.label} → ${status.label}',
    );
  }

  bool deleteProject(String id) {
    _require(AppModule.projects);
    if (paidFor(PaymentSource.projet, id) > 0) return false;
    if (invoiceFor(PaymentSource.projet, id) != null) return false;
    final project = projectById(id);
    if (project == null) return false;
    projects.removeWhere((item) => item.id == id);
    _touch(module: 'Projets', action: 'Suppression', details: project.name);
    return true;
  }

  void addProjectTask(String projectId, String title, DateTime? dueDate) {
    _require(AppModule.projects);
    if (title.trim().isEmpty) return;
    final index = projects.indexWhere((item) => item.id == projectId);
    if (index < 0) return;
    final project = projects[index];
    final tasks = [
      ...project.tasks,
      ProjectTask(id: _id('task'), title: title.trim(), dueDate: dueDate),
    ];
    projects[index] = project.copyWith(tasks: tasks);
    _touch(
      module: 'Projets',
      action: 'Nouvelle tâche',
      details: '${project.name} • ${title.trim()}',
    );
  }

  void toggleProjectTask(String projectId, String taskId) {
    _require(AppModule.projects);
    final index = projects.indexWhere((item) => item.id == projectId);
    if (index < 0) return;
    final project = projects[index];
    final tasks = project.tasks
        .map(
          (task) => task.id == taskId ? task.copyWith(done: !task.done) : task,
        )
        .toList();
    projects[index] = project.copyWith(tasks: tasks);
    _touch(
      module: 'Projets',
      action: 'Tâche mise à jour',
      details: project.name,
    );
  }

  void deleteProjectTask(String projectId, String taskId) {
    _require(AppModule.projects);
    final index = projects.indexWhere((item) => item.id == projectId);
    if (index < 0) return;
    final project = projects[index];
    projects[index] = project.copyWith(
      tasks: project.tasks.where((task) => task.id != taskId).toList(),
    );
    _touch(module: 'Projets', action: 'Tâche supprimée', details: project.name);
  }

  // -------------------------------------------------------------------------
  // Factures
  // -------------------------------------------------------------------------

  Invoice? invoiceFor(PaymentSource type, String sourceId) {
    for (final invoice in invoices) {
      if (invoice.sourceType == type && invoice.sourceId == sourceId) {
        return invoice;
      }
    }
    return null;
  }

  Invoice ensureOrderInvoice(String orderId) {
    if (!can(AppModule.invoices) && !can(AppModule.orders)) {
      throw StateError('Accès refusé : création de facture non autorisée.');
    }
    final existing = invoiceFor(PaymentSource.commande, orderId);
    if (existing != null) return existing;
    final order = orderById(orderId);
    if (order == null) throw StateError('Commande introuvable.');
    final invoice = Invoice(
      id: _id('invoice'),
      number: _nextNumber('FAC', invoices.map((item) => item.number)),
      date: DateTime.now(),
      clientName: order.clientName,
      clientPhone: order.clientPhone,
      lines: order.lines
          .map(
            (line) => InvoiceLine(
              description: line.description,
              quantity: line.quantity,
              unitPrice: line.unitPrice,
            ),
          )
          .toList(),
      discount: order.discount,
      sourceType: PaymentSource.commande,
      sourceId: order.id,
      createdBy: currentUserName,
      notes: order.notes,
    );
    invoices.insert(0, invoice);
    _touch(
      module: 'Factures',
      action: 'Création',
      details: '${invoice.number} • ${invoice.clientName}',
    );
    return invoice;
  }

  Invoice ensureSaleInvoice(String saleId) {
    if (!can(AppModule.invoices) && !can(AppModule.pos)) {
      throw StateError('Accès refusé : création de facture non autorisée.');
    }
    final existing = invoiceFor(PaymentSource.vente, saleId);
    if (existing != null) return existing;
    final sale = saleById(saleId);
    if (sale == null) throw StateError('Vente introuvable.');
    if (sale.cancelled) throw StateError('Cette vente est annulée.');
    final invoice = Invoice(
      id: _id('invoice'),
      number: _nextNumber('FAC', invoices.map((item) => item.number)),
      date: DateTime.now(),
      clientName: sale.clientName,
      lines: sale.items
          .map(
            (line) => InvoiceLine(
              description: line.name,
              quantity: line.quantity,
              unitPrice: line.unitPrice,
            ),
          )
          .toList(),
      discount: sale.discount,
      sourceType: PaymentSource.vente,
      sourceId: sale.id,
      createdBy: currentUserName,
      notes: sale.note,
    );
    invoices.insert(0, invoice);
    _touch(
      module: 'Factures',
      action: 'Création',
      details: '${invoice.number} • ${invoice.clientName}',
    );
    return invoice;
  }

  Invoice ensureEnrollmentInvoice(String enrollmentId) {
    if (!can(AppModule.invoices) && !can(AppModule.trainings)) {
      throw StateError('Accès refusé : création de facture non autorisée.');
    }
    final existing = invoiceFor(PaymentSource.formation, enrollmentId);
    if (existing != null) return existing;
    final enrollment = enrollmentById(enrollmentId);
    if (enrollment == null) throw StateError('Inscription introuvable.');
    final training = trainingById(enrollment.trainingId);
    final invoice = Invoice(
      id: _id('invoice'),
      number: _nextNumber('FAC', invoices.map((item) => item.number)),
      date: DateTime.now(),
      clientName: enrollment.studentName,
      clientPhone: enrollment.phone,
      lines: [
        InvoiceLine(
          description: 'Formation — ${training?.title ?? 'Inscription'}',
          quantity: 1,
          unitPrice: enrollment.fee,
        ),
      ],
      sourceType: PaymentSource.formation,
      sourceId: enrollment.id,
      createdBy: currentUserName,
      notes: enrollment.note,
    );
    invoices.insert(0, invoice);
    _touch(
      module: 'Factures',
      action: 'Création',
      details: '${invoice.number} • ${invoice.clientName}',
    );
    return invoice;
  }

  Invoice ensureProjectInvoice(String projectId) {
    if (!can(AppModule.invoices) && !can(AppModule.projects)) {
      throw StateError('Accès refusé : création de facture non autorisée.');
    }
    final existing = invoiceFor(PaymentSource.projet, projectId);
    if (existing != null) return existing;
    final project = projectById(projectId);
    if (project == null) throw StateError('Projet introuvable.');
    final invoice = Invoice(
      id: _id('invoice'),
      number: _nextNumber('FAC', invoices.map((item) => item.number)),
      date: DateTime.now(),
      clientName: project.clientName,
      lines: [
        InvoiceLine(
          description: '${project.type.label} — ${project.name}',
          quantity: 1,
          unitPrice: project.budget,
        ),
      ],
      sourceType: PaymentSource.projet,
      sourceId: project.id,
      createdBy: currentUserName,
      notes: project.notes,
    );
    invoices.insert(0, invoice);
    _touch(
      module: 'Factures',
      action: 'Création',
      details: '${invoice.number} • ${invoice.clientName}',
    );
    return invoice;
  }

  double invoicePaidAmount(Invoice invoice) =>
      paidFor(invoice.sourceType, invoice.sourceId);

  double invoiceBalance(Invoice invoice) =>
      math.max(0, invoice.total - invoicePaidAmount(invoice)).toDouble();

  void _syncOrderInvoice(Order order) {
    final index = invoices.indexWhere(
      (invoice) =>
          invoice.sourceType == PaymentSource.commande &&
          invoice.sourceId == order.id &&
          !invoice.cancelled,
    );
    if (index < 0) return;
    invoices[index] = invoices[index].copyWith(
      clientName: order.clientName,
      clientPhone: order.clientPhone,
      lines: order.lines
          .map(
            (line) => InvoiceLine(
              description: line.description,
              quantity: line.quantity,
              unitPrice: line.unitPrice,
            ),
          )
          .toList(),
      discount: order.discount,
      notes: order.notes,
    );
  }

  void _syncProjectInvoice(Project project) {
    final index = invoices.indexWhere(
      (invoice) =>
          invoice.sourceType == PaymentSource.projet &&
          invoice.sourceId == project.id &&
          !invoice.cancelled,
    );
    if (index < 0) return;
    invoices[index] = invoices[index].copyWith(
      clientName: project.clientName,
      lines: [
        InvoiceLine(
          description: '${project.type.label} — ${project.name}',
          quantity: 1,
          unitPrice: project.budget,
        ),
      ],
      notes: project.notes,
    );
  }

  void _syncEnrollmentInvoice(Enrollment enrollment) {
    final index = invoices.indexWhere(
      (invoice) =>
          invoice.sourceType == PaymentSource.formation &&
          invoice.sourceId == enrollment.id &&
          !invoice.cancelled,
    );
    if (index < 0) return;
    final training = trainingById(enrollment.trainingId);
    invoices[index] = invoices[index].copyWith(
      clientName: enrollment.studentName,
      clientPhone: enrollment.phone,
      lines: [
        InvoiceLine(
          description: 'Formation — ${training?.title ?? 'Inscription'}',
          quantity: 1,
          unitPrice: enrollment.fee,
        ),
      ],
      notes: enrollment.note,
    );
  }

  void cancelInvoiceFor(PaymentSource type, String sourceId) {
    final index = invoices.indexWhere(
      (invoice) => invoice.sourceType == type && invoice.sourceId == sourceId,
    );
    if (index < 0) return;
    invoices[index] = invoices[index].copyWith(cancelled: true);
  }

  void reactivateInvoiceFor(PaymentSource type, String sourceId) {
    final index = invoices.indexWhere(
      (invoice) => invoice.sourceType == type && invoice.sourceId == sourceId,
    );
    if (index < 0) return;
    invoices[index] = invoices[index].copyWith(cancelled: false);
  }

  // -------------------------------------------------------------------------
  // Caisse
  // -------------------------------------------------------------------------

  List<Payment> paymentsBetween(DateTime start, DateTime end) {
    final from = startOfDay(start);
    final to = endOfDay(end);
    return visiblePayments
        .where(
          (payment) =>
              !payment.date.isBefore(from) && !payment.date.isAfter(to),
        )
        .toList();
  }

  List<Expense> expensesBetween(DateTime start, DateTime end) {
    final from = startOfDay(start);
    final to = endOfDay(end);
    return visibleExpenses
        .where(
          (expense) =>
              !expense.date.isBefore(from) && !expense.date.isAfter(to),
        )
        .toList();
  }

  double revenueBetween(DateTime start, DateTime end) => paymentsBetween(
    start,
    end,
  ).fold<double>(0, (sum, payment) => sum + payment.amount);

  double expensesBetweenTotal(DateTime start, DateTime end) => expensesBetween(
    start,
    end,
  ).fold<double>(0, (sum, expense) => sum + expense.amount);

  double cashInOn(DateTime date) => visiblePayments
      .where(
        (payment) =>
            payment.method == PaymentMethod.especes &&
            isSameDay(payment.date, date),
      )
      .fold<double>(0, (sum, payment) => sum + payment.amount);

  double expensesOn(DateTime date) => visibleExpenses
      .where((expense) => isSameDay(expense.date, date))
      .fold<double>(0, (sum, expense) => sum + expense.amount);

  Map<PaymentMethod, double> methodTotalsOn(DateTime date) {
    final result = <PaymentMethod, double>{
      for (final method in PaymentMethod.values) method: 0,
    };
    for (final payment in visiblePayments.where(
      (payment) => isSameDay(payment.date, date),
    )) {
      result[payment.method] = (result[payment.method] ?? 0) + payment.amount;
    }
    return result;
  }

  double get suggestedOpeningFloat =>
      visibleClosures.isEmpty ? 0 : visibleClosures.first.counted;

  double get todayTheoreticalCash =>
      suggestedOpeningFloat +
      cashInOn(DateTime.now()) -
      expensesOn(DateTime.now());

  CashClosure createCashClosure({
    double? openingFloat,
    required double counted,
    String note = '',
  }) {
    _require(AppModule.cash);
    final day = startOfDay(DateTime.now());
    final opening = openingFloat ?? suggestedOpeningFloat;
    final cashIn = cashInOn(day);
    final cashOut = expensesOn(day);
    final theoretical = opening + cashIn - cashOut;
    final closure = CashClosure(
      id: _id('closure'),
      date: day,
      openingFloat: opening,
      cashIn: cashIn,
      cashOut: cashOut,
      theoretical: theoretical,
      counted: counted,
      note: note.trim(),
      closedBy: currentUserName,
      createdAt: DateTime.now(),
    );
    closures.insert(0, closure);
    _touch(
      module: 'Caisse',
      action: 'Clôture de caisse',
      details:
          'Théorique ${formatMoney(theoretical, symbol: settings.currencySymbol)} • Compté ${formatMoney(counted, symbol: settings.currencySymbol)} • Écart ${formatMoney(closure.difference, symbol: settings.currencySymbol)}',
    );
    return closure;
  }

  double get stockValue => visibleProducts.fold<double>(
    0,
    (sum, product) => sum + product.purchasePrice * product.stock,
  );

  double get totalReceivables {
    final financeAll = isAdmin || can(AppModule.cash);
    var total = 0.0;
    if (financeAll || can(AppModule.orders)) {
      for (final order in orders) {
        if (order.status == OrderStatus.annule) continue;
        total += math
            .max(0, order.total - paidFor(PaymentSource.commande, order.id))
            .toDouble();
      }
    }
    if (financeAll || can(AppModule.trainings)) {
      for (final enrollment in enrollments) {
        total += math
            .max(
              0,
              enrollment.fee - paidFor(PaymentSource.formation, enrollment.id),
            )
            .toDouble();
      }
    }
    if (financeAll || can(AppModule.projects)) {
      for (final project in projects) {
        if (project.status == ProjectStatus.annule) continue;
        total += math
            .max(0, project.budget - paidFor(PaymentSource.projet, project.id))
            .toDouble();
      }
    }
    return total;
  }

  // -------------------------------------------------------------------------
  // Indicateurs & rapports
  // -------------------------------------------------------------------------

  double get revenueToday {
    final now = DateTime.now();
    return revenueBetween(now, now);
  }

  double get revenueMonth {
    final now = DateTime.now();
    return revenueBetween(startOfMonth(now), endOfMonth(now));
  }

  double get expensesMonth {
    final now = DateTime.now();
    return expensesBetweenTotal(startOfMonth(now), endOfMonth(now));
  }

  double get profitMonth => revenueMonth - expensesMonth;

  List<ChartPoint> get last7DaysRevenue {
    final now = DateTime.now();
    return revenueSeries(
      startOfDay(now).subtract(const Duration(days: 6)),
      now,
    );
  }

  List<Order> get openOrders =>
      sortedOrders.where((order) => order.isOpen).toList();

  List<Product> get lowStockProducts => sortedProducts
      .where((product) => product.active && product.lowStock)
      .toList();

  List<Project> get activeProjects => sortedProjects
      .where(
        (project) =>
            project.status == ProjectStatus.enCours ||
            project.status == ProjectStatus.attenteClient,
      )
      .toList();

  int get activeTrainingsCount =>
      visibleTrainings.where((training) => training.active).length;

  double get collectedTrainingFees => visiblePayments
      .where((payment) => payment.sourceType == PaymentSource.formation)
      .fold<double>(0, (sum, payment) => sum + payment.amount);

  int get certificatesIssuedCount => visibleEnrollments
      .where(
        (enrollment) =>
            enrollment.certificate != null && !enrollment.certificate!.revoked,
      )
      .length;

  int get certificatesRevokedCount => visibleEnrollments
      .where((enrollment) => enrollment.certificate?.revoked == true)
      .length;

  int get certificatesPendingCount => visibleEnrollments
      .where(
        (enrollment) =>
            enrollment.certificate == null &&
            certificateBlocker(enrollment) == null,
      )
      .length;

  Map<PaymentSource, double> revenueBySource(DateTime start, DateTime end) {
    final result = <PaymentSource, double>{
      for (final source in PaymentSource.values) source: 0,
    };
    for (final payment in paymentsBetween(start, end)) {
      result[payment.sourceType] =
          (result[payment.sourceType] ?? 0) + payment.amount;
    }
    return result;
  }

  Map<PaymentMethod, double> revenueByMethod(DateTime start, DateTime end) {
    final result = <PaymentMethod, double>{
      for (final method in PaymentMethod.values) method: 0,
    };
    for (final payment in paymentsBetween(start, end)) {
      result[payment.method] = (result[payment.method] ?? 0) + payment.amount;
    }
    return result;
  }

  Map<ExpenseCategory, double> expensesByCategory(
    DateTime start,
    DateTime end,
  ) {
    final result = <ExpenseCategory, double>{
      for (final category in ExpenseCategory.values) category: 0,
    };
    for (final expense in expensesBetween(start, end)) {
      result[expense.category] =
          (result[expense.category] ?? 0) + expense.amount;
    }
    return result;
  }

  List<ChartPoint> revenueSeries(DateTime start, DateTime end) {
    final from = startOfDay(start);
    final to = startOfDay(end);
    if (to.isBefore(from)) return const [];
    final days = to.difference(from).inDays + 1;
    if (days <= 31) {
      return List.generate(days, (index) {
        final day = from.add(Duration(days: index));
        final value = visiblePayments
            .where((payment) => isSameDay(payment.date, day))
            .fold<double>(0, (sum, payment) => sum + payment.amount);
        return ChartPoint(formatDayShort(day), value);
      });
    }

    final points = <ChartPoint>[];
    var cursor = DateTime(from.year, from.month);
    final limit = DateTime(to.year, to.month);
    while (!cursor.isAfter(limit)) {
      final value = visiblePayments
          .where(
            (payment) =>
                payment.date.year == cursor.year &&
                payment.date.month == cursor.month,
          )
          .fold<double>(0, (sum, payment) => sum + payment.amount);
      points.add(ChartPoint(formatMonthShort(cursor), value));
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return points;
  }

  List<ServiceStat> topServices(DateTime start, DateTime end) {
    final data = <String, ServiceStat>{};
    for (final order in visibleOrders) {
      if (order.status == OrderStatus.annule) continue;
      if (order.createdAt.isBefore(startOfDay(start)) ||
          order.createdAt.isAfter(endOfDay(end))) {
        continue;
      }
      for (final line in order.lines) {
        final key = line.serviceId ?? line.description;
        final current = data[key];
        data[key] = ServiceStat(
          name: line.description,
          quantity: (current?.quantity ?? 0) + line.quantity,
          revenue: (current?.revenue ?? 0) + line.total,
        );
      }
    }
    final result = data.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    return result.take(8).toList();
  }

  List<ProductStat> topProducts(DateTime start, DateTime end) {
    final data = <String, ProductStat>{};
    for (final sale in visibleSales) {
      if (sale.cancelled) continue;
      if (sale.createdAt.isBefore(startOfDay(start)) ||
          sale.createdAt.isAfter(endOfDay(end))) {
        continue;
      }
      for (final line in sale.items) {
        final current = data[line.productId];
        data[line.productId] = ProductStat(
          name: line.name,
          quantity: (current?.quantity ?? 0) + line.quantity,
          revenue: (current?.revenue ?? 0) + line.total,
          cost: (current?.cost ?? 0) + line.purchasePrice * line.quantity,
        );
      }
    }
    final result = data.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    return result.take(8).toList();
  }

  // -------------------------------------------------------------------------
  // Marketing, réseaux sociaux & communication
  // -------------------------------------------------------------------------

  SocialAccount addSocialAccount({
    required SocialPlatform platform,
    required String accountName,
    String pageName = '',
    String url = '',
    String manager = '',
    SocialAccountStatus status = SocialAccountStatus.aConnecter,
    int followers = 0,
    double engagementRate = 0,
    String notes = '',
  }) {
    _require(AppModule.marketing);
    if (accountName.trim().isEmpty) {
      throw StateError('Le nom du compte ou de la page est obligatoire.');
    }
    final now = DateTime.now();
    final account = SocialAccount(
      id: _id('social'),
      platform: platform,
      accountName: accountName.trim(),
      pageName: pageName.trim(),
      url: url.trim(),
      manager: manager.trim(),
      status: status,
      followers: followers < 0 ? 0 : followers,
      engagementRate: engagementRate < 0 ? 0 : engagementRate,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    socialAccounts.insert(0, account);
    _touch(
      module: 'Marketing',
      action: 'Ajout compte social',
      details: '${platform.label} • ${account.accountName}',
    );
    return account;
  }

  void updateSocialAccount(SocialAccount account) {
    _require(AppModule.marketing);
    final index = socialAccounts.indexWhere((item) => item.id == account.id);
    if (index < 0) throw StateError('Compte social introuvable.');
    socialAccounts[index] = account.copyWith(updatedAt: DateTime.now());
    _touch(
      module: 'Marketing',
      action: 'Modification compte social',
      details: '${account.platform.label} • ${account.accountName}',
    );
  }

  void deleteSocialAccount(String id) {
    _require(AppModule.marketing);
    final account = socialAccounts.where((item) => item.id == id).firstOrNull;
    if (account == null) return;
    socialAccounts.removeWhere((item) => item.id == id);
    _touch(
      module: 'Marketing',
      action: 'Suppression compte social',
      details: '${account.platform.label} • ${account.accountName}',
    );
  }

  SocialPost addSocialPost({
    required String title,
    String content = '',
    required SocialPlatform platform,
    DateTime? scheduledAt,
    SocialPostStatus status = SocialPostStatus.idee,
    String assignedTo = '',
    String link = '',
  }) {
    _require(AppModule.marketing);
    if (title.trim().isEmpty) {
      throw StateError('Le titre de la publication est obligatoire.');
    }
    final now = DateTime.now();
    final post = SocialPost(
      id: _id('post'),
      title: title.trim(),
      content: content.trim(),
      platform: platform,
      scheduledAt: scheduledAt,
      status: status,
      assignedTo: assignedTo.trim(),
      link: link.trim(),
      createdAt: now,
      updatedAt: now,
    );
    socialPosts.insert(0, post);
    _touch(
      module: 'Marketing',
      action: 'Création publication',
      details: '${platform.label} • ${post.title}',
    );
    return post;
  }

  void updateSocialPost(SocialPost post) {
    _require(AppModule.marketing);
    final index = socialPosts.indexWhere((item) => item.id == post.id);
    if (index < 0) throw StateError('Publication introuvable.');
    socialPosts[index] = post.copyWith(updatedAt: DateTime.now());
    _touch(
      module: 'Marketing',
      action: 'Modification publication',
      details: '${post.platform.label} • ${post.title}',
    );
  }

  void deleteSocialPost(String id) {
    _require(AppModule.marketing);
    final post = socialPosts.where((item) => item.id == id).firstOrNull;
    if (post == null) return;
    socialPosts.removeWhere((item) => item.id == id);
    _touch(
      module: 'Marketing',
      action: 'Suppression publication',
      details: '${post.platform.label} • ${post.title}',
    );
  }

  MarketingCampaign addCampaign({
    required String name,
    String objective = '',
    required double budget,
    DateTime? startDate,
    DateTime? endDate,
    CampaignStatus status = CampaignStatus.planifiee,
    List<String> channels = const [],
    String results = '',
    String notes = '',
  }) {
    _require(AppModule.marketing);
    if (name.trim().isEmpty) {
      throw StateError('Le nom de la campagne est obligatoire.');
    }
    final now = DateTime.now();
    final campaign = MarketingCampaign(
      id: _id('campaign'),
      name: name.trim(),
      objective: objective.trim(),
      budget: budget < 0 ? 0 : budget,
      startDate: startDate,
      endDate: endDate,
      status: status,
      channels: channels
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(),
      results: results.trim(),
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    campaigns.insert(0, campaign);
    _touch(
      module: 'Marketing',
      action: 'Création campagne',
      details:
          '${campaign.name} • ${formatMoney(campaign.budget, symbol: settings.currencySymbol)}',
    );
    return campaign;
  }

  void updateCampaign(MarketingCampaign campaign) {
    _require(AppModule.marketing);
    final index = campaigns.indexWhere((item) => item.id == campaign.id);
    if (index < 0) throw StateError('Campagne introuvable.');
    campaigns[index] = campaign.copyWith(updatedAt: DateTime.now());
    _touch(
      module: 'Marketing',
      action: 'Modification campagne',
      details: campaign.name,
    );
  }

  void deleteCampaign(String id) {
    _require(AppModule.marketing);
    final campaign = campaigns.where((item) => item.id == id).firstOrNull;
    if (campaign == null) return;
    campaigns.removeWhere((item) => item.id == id);
    _touch(
      module: 'Marketing',
      action: 'Suppression campagne',
      details: campaign.name,
    );
  }

  CommunicationChannel addCommunicationChannel({
    required String name,
    required CommunicationChannelType type,
    String value = '',
    String responsible = '',
    bool active = true,
    String notes = '',
  }) {
    _require(AppModule.marketing);
    if (name.trim().isEmpty) {
      throw StateError('Le nom du moyen de communication est obligatoire.');
    }
    final now = DateTime.now();
    final channel = CommunicationChannel(
      id: _id('channel'),
      name: name.trim(),
      type: type,
      value: value.trim(),
      responsible: responsible.trim(),
      active: active,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    communicationChannels.insert(0, channel);
    _touch(
      module: 'Marketing',
      action: 'Ajout moyen de communication',
      details: '${type.label} • ${channel.name}',
    );
    return channel;
  }

  void updateCommunicationChannel(CommunicationChannel channel) {
    _require(AppModule.marketing);
    final index = communicationChannels.indexWhere(
      (item) => item.id == channel.id,
    );
    if (index < 0) throw StateError('Moyen de communication introuvable.');
    communicationChannels[index] = channel.copyWith(updatedAt: DateTime.now());
    _touch(
      module: 'Marketing',
      action: 'Modification moyen de communication',
      details: '${channel.type.label} • ${channel.name}',
    );
  }

  void deleteCommunicationChannel(String id) {
    _require(AppModule.marketing);
    final channel = communicationChannels
        .where((item) => item.id == id)
        .firstOrNull;
    if (channel == null) return;
    communicationChannels.removeWhere((item) => item.id == id);
    _touch(
      module: 'Marketing',
      action: 'Suppression moyen de communication',
      details: '${channel.type.label} • ${channel.name}',
    );
  }

  // -------------------------------------------------------------------------
  // Démonstration, sauvegarde & réinitialisation
  // -------------------------------------------------------------------------

  String exportBackup() {
    _requireAdmin();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'VisionX',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': _dataMap(),
    });
  }

  Future<void> importBackup(String raw) async {
    _requireAdmin();
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const FormatException('Le contenu de sauvegarde est invalide.');
    }
    if (decoded is! Map) {
      throw const FormatException('Le contenu de sauvegarde est invalide.');
    }
    final root = Map<String, dynamic>.from(decoded);
    final data = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : root;
    final rawUsers = data['users'];
    if (rawUsers is! List || rawUsers.isEmpty) {
      throw const FormatException(
        'La sauvegarde ne contient aucun compte utilisateur.',
      );
    }
    _apply(data);
    _updatedAt = DateTime.now();
    notifyListeners();
    await flush();
  }

  bool loadDemoData() {
    _requireAdmin();
    if (settings.demoLoaded) return false;
    final now = DateTime.now();
    final today = startOfDay(now);

    DateTime day(int ago, [int hour = 10]) =>
        DateTime(today.year, today.month, today.day - ago, hour);

    final c1 = Client(
      id: _id('client'),
      name: 'Kivu Tech',
      phone: '+243 990 111 222',
      email: 'contact@kivutech.cd',
      address: 'Goma, RDC',
      type: ClientType.entreprise,
      notes: 'Client entreprise — impression et développement web.',
      createdAt: day(32),
    );
    final c2 = Client(
      id: _id('client'),
      name: 'ONG Lumière',
      phone: '+243 991 333 444',
      email: 'projets@onglumiere.org',
      address: 'Kinshasa, RDC',
      type: ClientType.ong,
      notes: 'Rapports, formations et supports de communication.',
      createdAt: day(25),
    );
    final c3 = Client(
      id: _id('client'),
      name: 'Grâce Mbala',
      phone: '+243 992 555 666',
      type: ClientType.particulier,
      notes: 'Cliente régulière — impressions et formations.',
      createdAt: day(18),
    );
    final c4 = Client(
      id: _id('client'),
      name: 'Cabinet Horizon',
      phone: '+243 993 777 888',
      email: 'info@horizon.cd',
      type: ClientType.entreprise,
      notes: 'Saisie de dossiers et reliures.',
      createdAt: day(12),
    );
    clients.insertAll(0, [c1, c2, c3, c4]);

    String orderNo() => _nextNumber('CMD', orders.map((item) => item.number));
    Order order({
      required String clientName,
      String? clientId,
      String phone = '',
      required List<OrderLine> lines,
      required OrderStatus status,
      OrderPriority priority = OrderPriority.normale,
      String assignedTo = '',
      DateTime? dueDate,
      required DateTime createdAt,
    }) {
      final item = Order(
        id: _id('order'),
        number: orderNo(),
        clientId: clientId,
        clientName: clientName,
        clientPhone: phone,
        lines: lines,
        status: status,
        priority: priority,
        assignedTo: assignedTo,
        dueDate: dueDate,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
      orders.insert(0, item);
      return item;
    }

    final o1 = order(
      clientId: c1.id,
      clientName: c1.name,
      phone: c1.phone,
      lines: const [
        OrderLine(
          description: 'Flyers A5 couleur (200 ex.)',
          quantity: 200,
          unitPrice: 300,
        ),
      ],
      status: OrderStatus.livre,
      assignedTo: 'Chef des travaux',
      dueDate: day(13),
      createdAt: day(15),
    );
    final o2 = order(
      clientId: c2.id,
      clientName: c2.name,
      phone: c2.phone,
      lines: const [
        OrderLine(
          description: 'Photocopies noir & blanc A4',
          quantity: 500,
          unitPrice: 100,
        ),
      ],
      status: OrderStatus.pret,
      priority: OrderPriority.haute,
      assignedTo: 'Chef des travaux',
      dueDate: day(-1),
      createdAt: day(8),
    );
    order(
      clientId: c4.id,
      clientName: c4.name,
      phone: c4.phone,
      lines: const [
        OrderLine(
          description: 'Saisie rapport (40 pages)',
          quantity: 40,
          unitPrice: 500,
        ),
        OrderLine(description: 'Reliure', quantity: 2, unitPrice: 2000),
      ],
      status: OrderStatus.enCours,
      assignedTo: 'Secrétaire permanent',
      dueDate: day(-3),
      createdAt: day(3),
    );
    final o4 = order(
      clientId: c3.id,
      clientName: c3.name,
      phone: c3.phone,
      lines: const [
        OrderLine(
          description: 'Reliure de documents',
          quantity: 5,
          unitPrice: 2000,
        ),
      ],
      status: OrderStatus.livre,
      createdAt: day(1),
    );
    order(
      clientName: 'Client de passage',
      lines: const [
        OrderLine(
          description: 'Impression couleur A4',
          quantity: 100,
          unitPrice: 500,
        ),
      ],
      status: OrderStatus.enAttente,
      priority: OrderPriority.urgente,
      dueDate: day(-2),
      createdAt: day(0, 9),
    );

    String paymentNo() =>
        _nextNumber('REC', payments.map((item) => item.number));
    Payment addDemoPayment({
      required String clientName,
      String? clientId,
      required double amount,
      required PaymentMethod method,
      required PaymentSource sourceType,
      required String sourceId,
      required String label,
      required DateTime date,
    }) {
      final payment = Payment(
        id: _id('payment'),
        number: paymentNo(),
        date: date,
        clientId: clientId,
        clientName: clientName,
        amount: amount,
        method: method,
        sourceType: sourceType,
        sourceId: sourceId,
        label: label,
        receivedBy: 'Caissier',
      );
      payments.insert(0, payment);
      return payment;
    }

    addDemoPayment(
      clientName: o1.clientName,
      clientId: c1.id,
      amount: o1.total,
      method: PaymentMethod.mobileMoney,
      sourceType: PaymentSource.commande,
      sourceId: o1.id,
      label: 'Commande ${o1.number}',
      date: day(14),
    );
    addDemoPayment(
      clientName: o2.clientName,
      clientId: c2.id,
      amount: 20000,
      method: PaymentMethod.especes,
      sourceType: PaymentSource.commande,
      sourceId: o2.id,
      label: 'Acompte commande ${o2.number}',
      date: day(7),
    );
    addDemoPayment(
      clientName: o4.clientName,
      clientId: c3.id,
      amount: o4.total,
      method: PaymentMethod.especes,
      sourceType: PaymentSource.commande,
      sourceId: o4.id,
      label: 'Commande ${o4.number}',
      date: day(1),
    );

    // Vente d'un ordinateur avec sortie de stock.
    final hpIndex = products.indexWhere(
      (product) => product.name.contains('HP'),
    );
    if (hpIndex >= 0 && products[hpIndex].stock > 0) {
      final product = products[hpIndex];
      final sale = Sale(
        id: _id('sale'),
        number: _nextNumber('VTE', sales.map((item) => item.number)),
        clientName: 'Patrick Ilunga',
        items: [
          SaleLine(
            productId: product.id,
            name: product.name,
            quantity: 1,
            unitPrice: product.price,
            purchasePrice: product.purchasePrice,
          ),
        ],
        method: PaymentMethod.mobileMoney,
        seller: 'Caissier',
        note: 'Vente démonstration',
        createdAt: day(6),
      );
      sales.insert(0, sale);
      final updated = product.copyWith(stock: product.stock - 1);
      products[hpIndex] = updated;
      _stockMove(updated, -1, 'Vente', 'Vente ${sale.number}', date: day(6));
      addDemoPayment(
        clientName: sale.clientName,
        amount: sale.total,
        method: PaymentMethod.mobileMoney,
        sourceType: PaymentSource.vente,
        sourceId: sale.id,
        label: 'Vente ${sale.number}',
        date: day(6),
      );
    }

    // Inscriptions aux formations.
    String enrollmentId({
      required String trainingId,
      required String student,
      required String phone,
      required double fee,
      required DateTime date,
    }) {
      final enrollment = Enrollment(
        id: _id('enrollment'),
        trainingId: trainingId,
        studentName: student,
        phone: phone,
        enrolledAt: date,
        fee: fee,
      );
      enrollments.insert(0, enrollment);
      return enrollment.id;
    }

    final english = enrollmentId(
      trainingId: 'train-anglais-1',
      student: 'Sarah Kanku',
      phone: '+243 994 101 202',
      fee: 60000,
      date: day(10),
    );
    final office = enrollmentId(
      trainingId: 'train-bureautique',
      student: 'David Muteba',
      phone: '+243 995 303 404',
      fee: 80000,
      date: day(6),
    );
    enrollmentId(
      trainingId: 'train-web',
      student: 'Esther Nsimba',
      phone: '+243 996 505 606',
      fee: 150000,
      date: day(2),
    );

    addDemoPayment(
      clientName: 'Sarah Kanku',
      amount: 60000,
      method: PaymentMethod.especes,
      sourceType: PaymentSource.formation,
      sourceId: english,
      label: 'Inscription — Anglais débutant',
      date: day(10),
    );
    addDemoPayment(
      clientName: 'David Muteba',
      amount: 40000,
      method: PaymentMethod.mobileMoney,
      sourceType: PaymentSource.formation,
      sourceId: office,
      label: 'Acompte — Informatique bureautique',
      date: day(5),
    );

    final project = Project(
      id: _id('project'),
      name: 'Site web Kivu Tech',
      clientId: c1.id,
      clientName: c1.name,
      type: ProjectType.siteWeb,
      description:
          'Site vitrine responsive avec catalogue de services et prise de contact.',
      budget: 1200000,
      startDate: day(20),
      deadline: day(-25),
      status: ProjectStatus.enCours,
      assignedTo: 'Chef des travaux',
      tasks: [
        ProjectTask(
          id: _id('task'),
          title: 'Maquette validée',
          done: true,
          dueDate: day(16),
        ),
        ProjectTask(
          id: _id('task'),
          title: 'Intégration des pages',
          done: true,
          dueDate: day(9),
        ),
        ProjectTask(
          id: _id('task'),
          title: 'Formulaire de contact',
          done: false,
          dueDate: day(-4),
        ),
        ProjectTask(
          id: _id('task'),
          title: 'Mise en ligne',
          done: false,
          dueDate: day(-20),
        ),
      ],
      createdAt: day(20),
    );
    projects.insert(0, project);
    addDemoPayment(
      clientName: project.clientName,
      clientId: c1.id,
      amount: 600000,
      method: PaymentMethod.banque,
      sourceType: PaymentSource.projet,
      sourceId: project.id,
      label: 'Projet ${project.name}',
      date: day(5),
    );

    expenses.insertAll(0, [
      Expense(
        id: _id('expense'),
        label: 'Loyer du local',
        category: ExpenseCategory.loyer,
        amount: 250000,
        date: day(10),
        paidBy: 'Caissier',
      ),
      Expense(
        id: _id('expense'),
        label: 'Abonnement Internet',
        category: ExpenseCategory.internet,
        amount: 80000,
        date: day(9),
        paidBy: 'Caissier',
      ),
      Expense(
        id: _id('expense'),
        label: 'Fournitures de bureau',
        category: ExpenseCategory.fournitures,
        amount: 45000,
        date: day(4),
        paidBy: 'Secrétaire permanent',
      ),
      Expense(
        id: _id('expense'),
        label: 'Transport livraisons',
        category: ExpenseCategory.transport,
        amount: 20000,
        date: day(1),
        paidBy: 'Caissier',
      ),
      Expense(
        id: _id('expense'),
        label: 'Salaires (avance)',
        category: ExpenseCategory.salaires,
        amount: 450000,
        date: day(2),
        paidBy: 'Directeur Général',
      ),
    ]);

    invoices.insertAll(0, [
      Invoice(
        id: _id('invoice'),
        number: _nextNumber('FAC', invoices.map((item) => item.number)),
        date: day(14),
        clientName: o1.clientName,
        clientPhone: o1.clientPhone,
        lines: [
          InvoiceLine(
            description: o1.lines.first.description,
            quantity: o1.lines.first.quantity,
            unitPrice: o1.lines.first.unitPrice,
          ),
        ],
        sourceType: PaymentSource.commande,
        sourceId: o1.id,
        createdBy: 'Caissier',
      ),
      Invoice(
        id: _id('invoice'),
        number: _nextNumber('FAC', [
          ...invoices.map((item) => item.number),
          'FAC-${now.year}-0001',
        ]),
        date: day(5),
        clientName: project.clientName,
        lines: [
          InvoiceLine(
            description: 'Site web — ${project.name}',
            quantity: 1,
            unitPrice: project.budget,
          ),
        ],
        sourceType: PaymentSource.projet,
        sourceId: project.id,
        createdBy: 'Caissier',
      ),
    ]);

    settings = settings.copyWith(demoLoaded: true);
    _touch(
      module: 'Système',
      action: 'Démonstration',
      details:
          'Données de démonstration chargées (clients, commandes, ventes, formations, projet, dépenses).',
    );
    return true;
  }

  void resetOperations() {
    _requireAdmin();
    clients.clear();
    orders.clear();
    sales.clear();
    payments.clear();
    expenses.clear();
    enrollments.clear();
    projects.clear();
    invoices.clear();
    closures.clear();
    stockMoves.clear();
    audits.clear();
    socialAccounts.clear();
    socialPosts.clear();
    campaigns.clear();
    communicationChannels.clear();
    settings = settings.copyWith(demoLoaded: false);
    _touch(audit: false);
  }

  Future<void> factoryReset() async {
    _requireAdmin();
    _apply(buildSeedData());
    _updatedAt = DateTime.now();
    notifyListeners();
    await flush();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
