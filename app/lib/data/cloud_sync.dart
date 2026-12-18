import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import '../models/models.dart';

enum CloudState { disabled, offline, connecting, online, error }

class CloudSnapshot {
  const CloudSnapshot({
    required this.data,
    required this.updatedAt,
    required this.updatedBy,
  });

  final Map<String, dynamic> data;
  final DateTime updatedAt;
  final String updatedBy;
}

/// Passerelle entre VisionX et la base Supabase.
///
/// L'application reste utilisable hors ligne : la sauvegarde locale est
/// toujours prioritaire pour le démarrage, puis la synchronisation cloud est
/// tentée si une session Supabase est disponible.
class CloudSync extends ChangeNotifier {
  CloudSync._();

  static final CloudSync instance = CloudSync._();
  static const String _table = 'visionx_state';
  static const String _rowId = 'main';

  bool _initialized = false;
  bool _disposed = false;
  CloudState state = CloudState.disabled;
  String? lastError;
  DateTime? lastSync;

  SupabaseClient? get client => _initialized ? Supabase.instance.client : null;

  bool get isReady => _initialized;
  bool get isAuthenticated => client?.auth.currentUser != null;

  String? get currentEmail => client?.auth.currentUser?.email;

  String get statusLabel => switch (state) {
    CloudState.disabled => 'Supabase non configuré',
    CloudState.offline => 'Cloud non connecté',
    CloudState.connecting => 'Connexion au cloud…',
    CloudState.online => 'Cloud synchronisé',
    CloudState.error => 'Cloud indisponible',
  };

  String suggestedEmail(String? username) =>
      username == null || username.trim().isEmpty
      ? ''
      : SupabaseConfig.emailFor(username);

  Future<void> init() async {
    if (_initialized || !SupabaseConfig.isConfigured) return;
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
        debug: false,
      );
      _initialized = true;
      final session = Supabase.instance.client.auth.currentSession;
      state = session == null ? CloudState.offline : CloudState.online;
      Supabase.instance.client.auth.onAuthStateChange.listen((event) {
        if (event.event == AuthChangeEvent.signedOut ||
            event.event == AuthChangeEvent.tokenRefreshed) {
          state = Supabase.instance.client.auth.currentSession == null
              ? CloudState.offline
              : CloudState.online;
          _notify();
        }
      });
      _notify();
    } catch (error) {
      _initialized = false;
      state = CloudState.error;
      lastError = _message(error);
      _notify();
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    if (!_initialized) return false;
    state = CloudState.connecting;
    lastError = null;
    _notify();
    try {
      final response = await client!.auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(const Duration(seconds: 25));
      if (response.session == null) {
        throw const AuthException('Connexion Supabase refusée.');
      }
      state = CloudState.online;
      lastError = null;
      _notify();
      return true;
    } on AuthException catch (error) {
      state = CloudState.error;
      lastError = _message(error);
      _notify();
      return false;
    } on TimeoutException {
      state = CloudState.error;
      lastError = 'Délai dépassé : vérifiez la connexion Internet.';
      _notify();
      return false;
    } catch (error) {
      state = CloudState.error;
      lastError = _message(error);
      _notify();
      return false;
    }
  }

  Future<bool> signInWithUsername(String username, String password) =>
      signIn(email: SupabaseConfig.emailFor(username), password: password);

  Future<void> signOut() async {
    if (!_initialized) return;
    try {
      await client!.auth.signOut().timeout(const Duration(seconds: 15));
    } catch (error) {
      lastError = _message(error);
    }
    state = CloudState.offline;
    lastSync = null;
    _notify();
  }

  Future<void> updatePassword(String password) async {
    if (!isAuthenticated) return;
    try {
      await client!.auth
          .updateUser(UserAttributes(password: password))
          .timeout(const Duration(seconds: 20));
    } catch (error) {
      lastError = _message(error);
      _notify();
    }
  }

  Future<CloudSnapshot?> fetchState() async {
    if (!isAuthenticated) return null;
    final response = await client!
        .from(_table)
        .select('data, updated_at, updated_by')
        .eq('id', _rowId)
        .maybeSingle()
        .timeout(const Duration(seconds: 25));
    if (response == null) return null;
    final rawData = response['data'];
    return CloudSnapshot(
      data: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{},
      updatedAt:
          DateTime.tryParse(response['updated_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedBy: response['updated_by']?.toString() ?? '',
    );
  }

  Future<void> pushState({
    required Map<String, dynamic> data,
    required DateTime updatedAt,
    required String updatedBy,
  }) async {
    if (!isAuthenticated) return;
    final payload = <String, dynamic>{
      'id': _rowId,
      'data': data,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'updated_by': updatedBy,
    };
    await client!
        .from(_table)
        .upsert(payload, onConflict: 'id')
        .timeout(const Duration(seconds: 30));
    lastSync = DateTime.now();
    state = CloudState.online;
    lastError = null;
    _notify();
  }

  static String? _dateOnly(DateTime? date) {
    if (date == null) return null;
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Publie le catalogue des formations pour la page publique du site.
  ///
  /// Cette publication est facultative : si les tables publiques n'ont pas
  /// encore été créées, elle échoue silencieusement sans bloquer la synchro.
  Future<void> publishTrainingCatalog(
    List<Training> trainings, {
    String currency = 'CDF',
  }) async {
    if (!isAuthenticated) return;
    try {
      final rows = trainings
          .map(
            (training) => <String, dynamic>{
              'id': training.id,
              'title': training.title,
              'category': training.category.label,
              'level': training.level,
              'trainer': training.trainer,
              'schedule': training.schedule,
              'start_date': _dateOnly(training.startDate),
              'end_date': _dateOnly(training.endDate),
              'fee': training.fee,
              'currency': currency,
              'capacity': training.capacity,
              'description': training.description,
              'active': training.active,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          )
          .toList();
      if (rows.isNotEmpty) {
        await client!
            .from('visionx_public_trainings')
            .upsert(rows, onConflict: 'id')
            .timeout(const Duration(seconds: 20));
      }
      // Retire du catalogue public les formations supprimées localement.
      final ids = trainings.map((training) => training.id).toList();
      if (ids.isEmpty) {
        await client!
            .from('visionx_public_trainings')
            .delete()
            .neq('id', '')
            .timeout(const Duration(seconds: 20));
      } else {
        await client!
            .from('visionx_public_trainings')
            .delete()
            .not('id', 'in', '(${ids.join(',')})')
            .timeout(const Duration(seconds: 20));
      }
    } catch (_) {
      // Table publique non installée ou réseau indisponible : sans gravité.
    }
  }

  /// Enregistre ou met à jour un brevet dans le registre public vérifiable.
  Future<void> publishCertificate({
    required Training training,
    required Enrollment enrollment,
    required TrainingCertificate certificate,
    required String publishedBy,
  }) async {
    if (!isAuthenticated) {
      throw StateError('Session Supabase requise pour publier un brevet.');
    }
    await client!
        .from('visionx_certificates')
        .upsert(<String, dynamic>{
          'code': certificate.code.trim().toUpperCase(),
          'certificate_number': certificate.number,
          'student_name': enrollment.studentName,
          'training_title': training.title,
          'certificate_title': training.certificateHeading,
          'issued_at': certificate.issuedAt.toUtc().toIso8601String(),
          'score': certificate.score,
          'mention': certificate.mention,
          'attendance_percent': certificate.attendancePercent,
          'revoked': certificate.revoked,
          'revoked_reason': certificate.revokedReason,
          'published_at': DateTime.now().toUtc().toIso8601String(),
          'published_by': publishedBy,
        }, onConflict: 'code')
        .timeout(const Duration(seconds: 20));
  }

  Future<List<Map<String, dynamic>>> fetchRegistrations() async {
    if (!isAuthenticated) {
      throw StateError('Session Supabase requise pour lire les demandes.');
    }
    final response = await client!
        .from('visionx_registrations')
        .select('*')
        .eq('status', 'nouveau')
        .order('created_at', ascending: false)
        .limit(200)
        .timeout(const Duration(seconds: 25));
    return (response as List)
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> updateRegistrationStatus({
    required String id,
    required String status,
    required String processedBy,
  }) async {
    if (!isAuthenticated) {
      throw StateError('Session Supabase requise pour traiter une demande.');
    }
    await client!
        .from('visionx_registrations')
        .update(<String, dynamic>{
          'status': status,
          'processed_at': DateTime.now().toUtc().toIso8601String(),
          'processed_by': processedBy,
        })
        .eq('id', id)
        .timeout(const Duration(seconds: 20));
  }

  void markError(Object error) {
    lastError = _message(error);
    state = CloudState.error;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String _message(Object error) {
    if (error is AuthException) {
      final message = error.message.trim();
      if (message.toLowerCase().contains('invalid login credentials')) {
        return 'Identifiants Supabase incorrects. Vérifiez que le compte cloud existe.';
      }
      if (message.toLowerCase().contains('email not confirmed')) {
        return 'Email Supabase non confirmé. Confirmez le compte dans Supabase.';
      }
      return message.isEmpty ? 'Connexion Supabase impossible.' : message;
    }
    if (error is PostgrestException) {
      if (error.code == '42501' || error.code == 'PGRST301') {
        return 'Accès refusé par les règles RLS. Exécutez supabase/setup.sql.';
      }
      return error.message;
    }
    if (error is TimeoutException) {
      return 'Délai dépassé : vérifiez la connexion Internet.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
}
