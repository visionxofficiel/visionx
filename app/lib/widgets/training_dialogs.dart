import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import 'common.dart';
import 'forms.dart';

/// Formulaire complet d'inscription d'un apprenant à une formation.
///
/// Les informations d'identité servent à établir le brevet de fin de
/// formation ; le numéro d'inscription est attribué automatiquement.
class EnrollmentFormDialog extends StatefulWidget {
  const EnrollmentFormDialog({
    super.key,
    required this.training,
    this.enrollment,
  });

  final Training training;
  final Enrollment? enrollment;

  @override
  State<EnrollmentFormDialog> createState() => _EnrollmentFormDialogState();
}

class _EnrollmentFormDialogState extends State<EnrollmentFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _birthPlace;
  late final TextEditingController _address;
  late final TextEditingController _idNumber;
  late final TextEditingController _fee;
  late final TextEditingController _note;
  DateTime? _birthDate;
  String _genderKey = '';
  String? _clientId;
  String _photoData = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    final enrollment = widget.enrollment;
    _name = TextEditingController(text: enrollment?.studentName ?? '');
    _phone = TextEditingController(text: enrollment?.phone ?? '');
    _email = TextEditingController(text: enrollment?.email ?? '');
    _birthPlace = TextEditingController(text: enrollment?.birthPlace ?? '');
    _address = TextEditingController(text: enrollment?.address ?? '');
    _idNumber = TextEditingController(text: enrollment?.idNumber ?? '');
    _fee = TextEditingController(
      text: (enrollment?.fee ?? widget.training.fee).toStringAsFixed(0),
    );
    _note = TextEditingController(text: enrollment?.note ?? '');
    _birthDate = enrollment?.birthDate;
    _genderKey = enrollment?.gender?.name ?? '';
    _clientId = enrollment?.clientId;
    _photoData = enrollment?.photoData ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _birthPlace.dispose();
    _address.dispose();
    _idNumber.dispose();
    _fee.dispose();
    _note.dispose();
    super.dispose();
  }

  Gender? _genderFromKey(String key) => switch (key) {
    'femme' => Gender.femme,
    'homme' => Gender.homme,
    'autre' => Gender.autre,
    _ => null,
  };

  Uint8List? _photoBytes() {
    final value = _photoData.trim();
    if (value.isEmpty) return null;
    final comma = value.indexOf(',');
    final raw = value.startsWith('data:') && comma >= 0
        ? value.substring(comma + 1)
        : value;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickPhoto() async {
    try {
      const typeGroup = XTypeGroup(
        label: 'Photo d’identité',
        extensions: ['jpg', 'jpeg', 'png'],
        mimeTypes: ['image/jpeg', 'image/png'],
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 1200000) {
        setState(() => _error = 'La photo doit faire moins de 1,2 Mo.');
        return;
      }
      final name = file.name.toLowerCase();
      final mime = name.endsWith('.png') ? 'image/png' : 'image/jpeg';
      setState(() {
        _photoData = 'data:$mime;base64,${base64Encode(bytes)}';
        _error = null;
      });
    } catch (error) {
      setState(() => _error = 'Impossible de lire cette photo : $error');
    }
  }

  void _save() {
    final store = context.read<AppStore>();
    final fee = parseAmount(_fee.text);
    if (fee == null || fee < 0) {
      setState(() => _error = 'Indiquez des frais valides.');
      return;
    }
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Le nom de l’apprenant est obligatoire.');
      return;
    }
    if (_photoData.trim().isEmpty) {
      setState(
        () => _error =
            'Ajoutez une photo d’identité : elle sera imprimée sur le brevet.',
      );
      return;
    }
    try {
      final gender = _genderFromKey(_genderKey);
      if (widget.enrollment == null) {
        store.enrollStudent(
          trainingId: widget.training.id,
          studentName: _name.text,
          phone: _phone.text,
          email: _email.text,
          birthDate: _birthDate,
          birthPlace: _birthPlace.text,
          gender: gender,
          address: _address.text,
          idNumber: _idNumber.text,
          photoData: _photoData,
          clientId: _clientId,
          fee: fee,
          note: _note.text,
        );
      } else {
        final existing = widget.enrollment!;
        store.updateEnrollment(
          Enrollment(
            id: existing.id,
            trainingId: existing.trainingId,
            clientId: _clientId,
            studentName: _name.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            birthDate: _birthDate,
            birthPlace: _birthPlace.text.trim(),
            gender: gender,
            address: _address.text.trim(),
            idNumber: _idNumber.text.trim(),
            photoData: _photoData,
            registrationNumber: existing.registrationNumber,
            enrolledAt: existing.enrolledAt,
            fee: fee,
            note: _note.text.trim(),
            attendancePercent: existing.attendancePercent,
            score: existing.score,
            evaluation: existing.evaluation,
            status: existing.status,
            certificate: existing.certificate,
          ),
        );
      }
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final existing = widget.enrollment;
    return AppDialog(
      title: existing == null
          ? 'Inscrire un apprenant'
          : 'Modifier l’inscription',
      subtitle: widget.training.title,
      maxWidth: 780,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: const Text('Enregistrer'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (existing != null) ...[
            InfoBanner(
              message:
                  'N° d’inscription : ${existing.displayRegistrationNumber}',
              color: AppColors.primary,
              icon: Icons.confirmation_number_outlined,
            ),
            const SizedBox(height: 12),
          ],
          if (existing?.certificate != null) ...[
            InfoBanner(
              message:
                  'Un brevet (${existing!.certificate!.number}) a déjà été délivré. Modifier l’identité ici ne modifie pas le brevet déjà imprimé.',
              color: AppColors.amber,
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 12),
          ],
          Text(
            'IDENTITÉ DE L’APPRENANT',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          AppDropdown<String?>(
            label: 'Client enregistré (facultatif)',
            icon: Icons.people_alt_outlined,
            value: _clientId,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Saisie libre'),
              ),
              for (final client in store.sortedClients)
                DropdownMenuItem<String?>(
                  value: client.id,
                  child: Text(client.name),
                ),
            ],
            onChanged: (value) {
              setState(() {
                _clientId = value;
                if (value != null) {
                  final client = store.clientById(value);
                  if (client != null) {
                    _name.text = client.name;
                    _phone.text = client.phone;
                  }
                }
              });
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            autofocus: existing == null,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nom complet de l’apprenant *',
              prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: Icon(Icons.phone_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
                ),
              ),
              AppDateField(
                label: 'Date de naissance',
                value: _birthDate,
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
                icon: Icons.cake_outlined,
                onChanged: (value) => setState(() => _birthDate = value),
              ),
              TextField(
                controller: _birthPlace,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Lieu de naissance',
                  prefixIcon: Icon(Icons.location_city_outlined, size: 19),
                ),
              ),
              AppDropdown<String>(
                label: 'Genre',
                icon: Icons.wc_rounded,
                value: _genderKey,
                items: const [
                  DropdownMenuItem(value: '', child: Text('Non précisé')),
                  DropdownMenuItem(value: 'femme', child: Text('Féminin')),
                  DropdownMenuItem(value: 'homme', child: Text('Masculin')),
                  DropdownMenuItem(value: 'autre', child: Text('Autre')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _genderKey = value);
                },
              ),
              TextField(
                controller: _idNumber,
                decoration: const InputDecoration(
                  labelText: 'N° pièce d’identité',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _address,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixIcon: Icon(Icons.home_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'PHOTO D’IDENTITÉ *',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 92,
                height: 112,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.35,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.6,
                    ),
                  ),
                ),
                child: _photoBytes() == null
                    ? Icon(
                        Icons.person_outline_rounded,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    : Image.memory(
                        _photoBytes()!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.broken_image_outlined,
                          size: 34,
                          color: theme.colorScheme.error,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Photo passeport récente sur fond clair, obligatoire pour '
                      'établir le brevet. Formats JPG ou PNG, 1,2 Mo maximum.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _photoBytes() == null
                                ? 'Choisir une photo'
                                : 'Remplacer la photo',
                          ),
                        ),
                        if (_photoBytes() != null)
                          TextButton.icon(
                            onPressed: () => setState(() => _photoData = ''),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Retirer'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'FRAIS & INFORMATIONS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          FormGrid(
            children: [
              TextField(
                controller: _fee,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Frais convenus',
                  prefixIcon: const Icon(Icons.payments_outlined, size: 19),
                  suffixText: store.settings.currencySymbol,
                ),
              ),
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note interne',
                  prefixIcon: Icon(Icons.notes_rounded, size: 19),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: _error!,
              color: theme.colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

/// Saisie de l'assiduité, de la note et de l'évaluation finale.
///
/// Le bouton « Délivrer le brevet » n'est actif que lorsque toutes les
/// conditions paramétrées sur la formation sont remplies.
class EnrollmentEvaluationDialog extends StatefulWidget {
  const EnrollmentEvaluationDialog({super.key, required this.enrollment});

  final Enrollment enrollment;

  @override
  State<EnrollmentEvaluationDialog> createState() =>
      _EnrollmentEvaluationDialogState();
}

class _EnrollmentEvaluationDialogState
    extends State<EnrollmentEvaluationDialog> {
  late final TextEditingController _attendance;
  late final TextEditingController _score;
  late final TextEditingController _mention;
  late final TextEditingController _evaluation;
  late EnrollmentStatus _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    final enrollment = widget.enrollment;
    _attendance = TextEditingController(
      text: '${enrollment.attendancePercent}',
    );
    _score = TextEditingController(
      text: enrollment.score == null
          ? ''
          : enrollment.score!.toStringAsFixed(2),
    );
    _mention = TextEditingController(
      text: enrollment.certificate?.mention ?? '',
    );
    _evaluation = TextEditingController(text: enrollment.evaluation);
    _status = enrollment.certificate != null
        ? EnrollmentStatus.certifie
        : enrollment.status;
  }

  @override
  void dispose() {
    _attendance.dispose();
    _score.dispose();
    _mention.dispose();
    _evaluation.dispose();
    super.dispose();
  }

  int? get _attendanceValue => parseIntValue(_attendance.text);

  double? get _scoreValue =>
      _score.text.trim().isEmpty ? null : parseAmount(_score.text);

  bool _canIssueLocally(AppStore store) {
    if (widget.enrollment.certificate != null) return false;
    final training = store.trainingById(widget.enrollment.trainingId);
    if (training == null) return false;
    if (_status == EnrollmentStatus.abandonne) return false;
    final attendance = _attendanceValue;
    final score = _scoreValue;
    if (attendance == null ||
        attendance < 0 ||
        attendance > 100 ||
        attendance < training.attendanceRequired) {
      return false;
    }
    if (score == null || score < 0 || score > 20 || score < training.passMark) {
      return false;
    }
    if (training.requirePaymentForCertificate) {
      final remaining =
          widget.enrollment.fee -
          store.paidFor(PaymentSource.formation, widget.enrollment.id);
      if (remaining > 0.009) return false;
    }
    return true;
  }

  String? _blockerForCurrentValues(AppStore store) {
    final training = store.trainingById(widget.enrollment.trainingId);
    if (training == null) return 'Formation introuvable.';
    if (widget.enrollment.certificate != null) return null;
    if (_status == EnrollmentStatus.abandonne) {
      return 'Inscription abandonnée.';
    }
    final attendance = _attendanceValue;
    if (attendance == null || attendance < 0 || attendance > 100) {
      return 'Indiquez une assiduité valide entre 0 et 100 %.';
    }
    if (attendance < training.attendanceRequired) {
      return 'Présence insuffisante : minimum ${training.attendanceRequired} %.';
    }
    final score = _scoreValue;
    if (score == null || score < 0 || score > 20) {
      return 'Indiquez une note valide entre 0 et 20.';
    }
    if (score < training.passMark) {
      return 'Note insuffisante : minimum ${training.passMark.toStringAsFixed(1)}/20.';
    }
    if (training.requirePaymentForCertificate) {
      final remaining =
          widget.enrollment.fee -
          store.paidFor(PaymentSource.formation, widget.enrollment.id);
      if (remaining > 0.009) {
        return 'Solde restant : ${formatMoney(remaining, symbol: store.settings.currencySymbol)}.';
      }
    }
    return null;
  }

  void _save({required bool issue}) {
    final store = context.read<AppStore>();
    final attendance = _attendanceValue;
    if (attendance == null || attendance < 0 || attendance > 100) {
      setState(
        () => _error = 'Indiquez une assiduité valide entre 0 et 100 %.',
      );
      return;
    }
    final rawScore = _score.text.trim();
    final score = rawScore.isEmpty ? null : parseAmount(rawScore);
    if (rawScore.isNotEmpty && (score == null || score < 0 || score > 20)) {
      setState(() => _error = 'Indiquez une note valide entre 0 et 20.');
      return;
    }
    try {
      final existing = widget.enrollment;
      final updated = Enrollment(
        id: existing.id,
        trainingId: existing.trainingId,
        clientId: existing.clientId,
        studentName: existing.studentName,
        phone: existing.phone,
        email: existing.email,
        birthDate: existing.birthDate,
        birthPlace: existing.birthPlace,
        gender: existing.gender,
        address: existing.address,
        idNumber: existing.idNumber,
        photoData: existing.photoData,
        registrationNumber: existing.registrationNumber,
        enrolledAt: existing.enrolledAt,
        fee: existing.fee,
        note: existing.note,
        attendancePercent: attendance,
        score: score,
        evaluation: _evaluation.text.trim(),
        status: existing.certificate != null
            ? EnrollmentStatus.certifie
            : _status,
        certificate: existing.certificate,
      );
      store.updateEnrollment(updated);
      if (issue) {
        final blocker = store.certificateBlocker(updated);
        if (blocker != null) {
          setState(() => _error = blocker);
          return;
        }
        store.issueCertificate(
          enrollmentId: existing.id,
          mention: _mention.text.trim().isEmpty ? null : _mention.text.trim(),
          issuedBy: store.currentUserName,
        );
      }
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = Theme.of(context);
    final enrollment = widget.enrollment;
    final training = store.trainingById(enrollment.trainingId);
    final certificate = enrollment.certificate;
    final locked = certificate != null;
    final blocker = locked ? null : _blockerForCurrentValues(store);
    final canIssue = !locked && _canIssueLocally(store);
    final remaining =
        enrollment.fee - store.paidFor(PaymentSource.formation, enrollment.id);

    return AppDialog(
      title: 'Évaluation & brevet',
      subtitle:
          '${enrollment.studentName} • ${training?.title ?? 'Formation supprimée'}',
      maxWidth: 700,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(locked ? 'Fermer' : 'Annuler'),
        ),
        if (!locked)
          OutlinedButton.icon(
            onPressed: () => _save(issue: false),
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text('Enregistrer'),
          ),
        if (!locked)
          FilledButton.icon(
            onPressed: canIssue ? () => _save(issue: true) : null,
            icon: const Icon(Icons.workspace_premium_rounded, size: 18),
            label: const Text('Délivrer le brevet'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (certificate != null) ...[
            InfoBanner(
              message: certificate.revoked
                  ? 'Brevet ${certificate.number} révoqué le ${formatDate(certificate.revokedAt)}${certificate.revokedReason.trim().isEmpty ? '' : ' — ${certificate.revokedReason}'}'
                  : 'Brevet ${certificate.number} délivré le ${formatDate(certificate.issuedAt)} • Mention : ${certificate.mention} • Code : ${certificate.code}',
              color: certificate.revoked ? AppColors.rose : AppColors.green,
              icon: certificate.revoked
                  ? Icons.gpp_bad_outlined
                  : Icons.verified_rounded,
            ),
            const SizedBox(height: 12),
          ],
          if (training != null)
            InfoBanner(
              message:
                  'Critères du brevet : note ≥ ${training.passMark.toStringAsFixed(1)}/20 • présence ≥ ${training.attendanceRequired} %${training.requirePaymentForCertificate ? ' • frais intégralement réglés' : ''}.',
              color: AppColors.primary,
              icon: Icons.rule_rounded,
            ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _attendance,
                enabled: !locked,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Assiduité',
                  prefixIcon: Icon(Icons.event_available_rounded, size: 19),
                  suffixText: '%',
                ),
              ),
              TextField(
                controller: _score,
                enabled: !locked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Note finale',
                  prefixIcon: Icon(Icons.grade_outlined, size: 19),
                  suffixText: '/ 20',
                ),
              ),
              AppDropdown<EnrollmentStatus>(
                label: 'Statut de l’apprenant',
                icon: Icons.flag_outlined,
                value: _status,
                enabled: !locked,
                items: [
                  for (final status in EnrollmentStatus.values)
                    if (status != EnrollmentStatus.certifie || locked)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              TextField(
                controller: _mention,
                enabled: !locked && canIssue,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Mention (facultatif)',
                  hintText: enrollment.score == null
                      ? 'Calculée selon la note'
                      : AppStore.mentionForScore(enrollment.score!),
                  prefixIcon: const Icon(
                    Icons.workspace_premium_outlined,
                    size: 19,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!locked) ...[
            InfoBanner(
              message: blocker == null
                  ? 'Tous les critères sont remplis : le brevet peut être délivré.'
                  : 'Brevet non délivrable : $blocker',
              color: blocker == null ? AppColors.green : AppColors.amber,
              icon: blocker == null
                  ? Icons.verified_outlined
                  : Icons.hourglass_bottom_rounded,
            ),
            const SizedBox(height: 12),
          ],
          if (remaining > 0.009 && training != null) ...[
            InfoBanner(
              message:
                  'Solde restant sur la formation : ${formatMoney(remaining, symbol: store.settings.currencySymbol)}.',
              color: AppColors.amber,
              icon: Icons.account_balance_wallet_outlined,
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _evaluation,
            enabled: !locked,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Observations de fin de formation',
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: _error!,
              color: theme.colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

/// Sélecteur de formation utilisé pour les nouvelles inscriptions et
/// l'import des demandes envoyées depuis le site public.
class TrainingPickerDialog extends StatefulWidget {
  const TrainingPickerDialog({
    super.key,
    this.title = 'Choisir une formation',
    this.subtitle,
    this.preselectedTitle,
  });

  final String title;
  final String? subtitle;
  final String? preselectedTitle;

  @override
  State<TrainingPickerDialog> createState() => _TrainingPickerDialogState();
}

class _TrainingPickerDialogState extends State<TrainingPickerDialog> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Training> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    final trainings = store.visibleTrainings
        .where((training) => training.active)
        .where((training) {
          if (query.isEmpty) return true;
          return training.title.toLowerCase().contains(query) ||
              training.category.label.toLowerCase().contains(query);
        })
        .toList();
    final preferred = widget.preselectedTitle?.trim().toLowerCase();
    if (preferred != null && preferred.isNotEmpty) {
      trainings.sort((a, b) {
        final aMatch = a.title.trim().toLowerCase() == preferred;
        final bMatch = b.title.trim().toLowerCase() == preferred;
        if (aMatch == bMatch) return 0;
        return aMatch ? -1 : 1;
      });
    }
    return trainings;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final trainings = _filtered(store);
    return AppDialog(
      title: widget.title,
      subtitle: widget.subtitle,
      maxWidth: 640,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            autofocus: true,
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              labelText: 'Rechercher une formation',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 12),
          if (trainings.isEmpty)
            const EmptyState(
              icon: Icons.school_outlined,
              title: 'Aucune formation active',
              message:
                  'Créez ou réactivez une formation dans l’onglet Formations.',
            )
          else
            for (final training in trainings)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      child: Icon(
                        Icons.school_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      training.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [
                        training.category.label,
                        if (training.level.trim().isNotEmpty)
                          training.level.trim(),
                        '${store.enrollmentsFor(training.id).length}/${training.capacity} inscrit(s)',
                      ].join(' • '),
                    ),
                    trailing: Text(
                      formatMoney(
                        training.fee,
                        symbol: store.settings.currencySymbol,
                        decimals: store.settings.currency == 'USD' ? 2 : 0,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onTap: () => Navigator.of(context).pop(training),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

Future<Training?> pickTraining(
  BuildContext context, {
  String title = 'Choisir une formation',
  String? subtitle,
  String? preselectedTitle,
}) => showDialog<Training>(
  context: context,
  builder: (_) => TrainingPickerDialog(
    title: title,
    subtitle: subtitle,
    preselectedTitle: preselectedTitle,
  ),
);
