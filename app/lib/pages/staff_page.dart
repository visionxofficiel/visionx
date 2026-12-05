import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  final _search = TextEditingController();
  String _query = '';
  UserRole? _role;
  int _status = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AppUser> _filtered(AppStore store) {
    final query = _query.trim().toLowerCase();
    final users = [...store.visibleUsers]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return users.where((user) {
      if (_role != null && user.role != _role) return false;
      if (_status == 1 && !user.active) return false;
      if (_status == 2 && user.active) return false;
      if (query.isEmpty) return true;
      return user.name.toLowerCase().contains(query) ||
          user.username.toLowerCase().contains(query) ||
          user.phone.toLowerCase().contains(query) ||
          user.role.label.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final isAdmin = store.isAdmin;
    final users = _filtered(store);
    final active = store.visibleUsers.where((user) => user.active).length;
    final inactive = store.visibleUsers.length - active;
    final roles = store.visibleUsers.map((user) => user.role).toSet().length;

    return AppPage(
      children: [
        PageHeader(
          title: isAdmin ? 'Personnel' : 'Ma fiche personnel',
          subtitle: isAdmin
              ? 'Gérez les comptes de l’équipe et leurs périmètres de service.'
              : 'Votre profil, vos accès et votre mot de passe. Les actions restent nominatives dans le journal.',
          actions: [
            if (isAdmin)
              FilledButton.icon(
                onPressed: () => _openForm(context),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Nouvel utilisateur'),
              ),
          ],
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 220,
          children: [
            StatCard(
              label: 'Comptes',
              value: '${store.visibleUsers.length}',
              icon: Icons.badge_rounded,
              color: AppColors.primary,
              caption: '$roles rôle(s) représenté(s)',
            ),
            StatCard(
              label: 'Comptes actifs',
              value: '$active',
              icon: Icons.verified_user_rounded,
              color: AppColors.green,
              caption: 'Peuvent se connecter',
            ),
            StatCard(
              label: 'Comptes suspendus',
              value: '$inactive',
              icon: Icons.person_off_rounded,
              color: inactive == 0 ? AppColors.teal : AppColors.amber,
              caption: 'Accès désactivé',
            ),
            StatCard(
              label: 'Session en cours',
              value: store.currentUserName,
              icon: Icons.account_circle_rounded,
              color: AppColors.violet,
              caption: store.currentUser?.role.label ?? '—',
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoBanner(
                message: isAdmin
                    ? 'Chaque profil ne voit que les modules de son service. Le DG voit tout, et chaque action reste nominative dans le journal d’audit.'
                    : 'Votre fiche et vos actions sont visibles par vous seul. Le DG conserve une vue d’ensemble pour le pilotage et l’audit.',
                icon: Icons.shield_outlined,
                color: AppColors.primary,
              ),
              if (!isAdmin && store.currentUser != null) ...[
                const SizedBox(height: 16),
                SectionTitle(
                  title: 'Mes accès',
                  subtitle: store.currentUser!.role.accessSummary,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final module in store.currentUser!.role.modules)
                      StatusChip(
                        label: module.label,
                        color: module == AppModule.settings
                            ? AppColors.slate
                            : AppColors.primary,
                        dense: true,
                      ),
                  ],
                ),
              ],
              if (isAdmin) ...[
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppSearchField(
                          controller: _search,
                          width: constraints.maxWidth >= 760
                              ? 320
                              : constraints.maxWidth,
                          hint: 'Rechercher un nom, un identifiant…',
                          onChanged: (value) => setState(() => _query = value),
                        ),
                        SizedBox(
                          width: 220,
                          child: AppDropdown<UserRole?>(
                            label: 'Rôle',
                            icon: Icons.work_outline_rounded,
                            value: _role,
                            items: [
                              const DropdownMenuItem<UserRole?>(
                                value: null,
                                child: Text('Tous les rôles'),
                              ),
                              for (final role in UserRole.values)
                                DropdownMenuItem<UserRole?>(
                                  value: role,
                                  child: Text(role.label),
                                ),
                            ],
                            onChanged: (value) => setState(() => _role = value),
                          ),
                        ),
                        for (var index = 0; index < 3; index++)
                          ChoiceChip(
                            label: Text(switch (index) {
                              0 => 'Tous',
                              1 => 'Actifs',
                              _ => 'Suspendus',
                            }),
                            selected: _status == index,
                            onSelected: (_) => setState(() => _status = index),
                          ),
                      ],
                    );
                  },
                ),
              ],
              const SizedBox(height: 16),
              if (users.isEmpty)
                const EmptyState(
                  icon: Icons.group_off_outlined,
                  title: 'Aucun utilisateur',
                  message:
                      'Ajoutez les membres de l’équipe pour tracer leurs actions.',
                )
              else
                for (final user in users)
                  _UserRow(
                    user: user,
                    isMe: store.currentUser?.id == user.id,
                    canManage: isAdmin,
                    onEdit: () => _openForm(context, user: user),
                    onPassword: () => _resetPassword(context, user),
                    onToggle: isAdmin ? () => _toggle(context, user) : null,
                    onDelete: isAdmin ? () => _delete(context, user) : null,
                  ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                title: 'Rôles de l’équipe',
                subtitle: 'Repères métiers utilisés dans VisionX',
              ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                minItemWidth: 230,
                spacing: 10,
                children: [
                  for (final role in UserRole.values)
                    _RoleTile(
                      role: role,
                      count: store.visibleUsers
                          .where((user) => user.role == role && user.active)
                          .length,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openForm(BuildContext context, {AppUser? user}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _UserFormDialog(user: user),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(
      context,
      user == null ? 'Utilisateur créé.' : 'Utilisateur mis à jour.',
    );
  }

  Future<void> _resetPassword(BuildContext context, AppUser user) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(user: user),
    );
    if (!context.mounted || saved != true) return;
    showAppSnack(context, 'Mot de passe mis à jour.');
  }

  Future<void> _toggle(BuildContext context, AppUser user) async {
    try {
      context.read<AppStore>().setUserActive(user.id, !user.active);
      if (!context.mounted) return;
      showAppSnack(
        context,
        user.active ? 'Compte suspendu.' : 'Compte réactivé.',
      );
    } on StateError catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, error.message, error: true);
    }
  }

  Future<void> _delete(BuildContext context, AppUser user) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer l’utilisateur',
      message:
          'Supprimer définitivement le compte de ${user.name} ? Ses actions passées resteront visibles dans le journal d’audit.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      context.read<AppStore>().deleteUser(user.id);
      if (!context.mounted) return;
      showAppSnack(context, 'Utilisateur supprimé.');
    } on StateError catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, error.message, error: true);
    }
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({
    required this.user,
    required this.isMe,
    required this.canManage,
    required this.onEdit,
    required this.onPassword,
    this.onToggle,
    this.onDelete,
  });

  final AppUser user;
  final bool isMe;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onPassword;
  final VoidCallback? onToggle;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          InitialsAvatar(name: user.name, size: 40),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      const StatusChip(
                        label: 'Vous',
                        color: AppColors.primary,
                        dense: true,
                      ),
                    ],
                  ],
                ),
                Text(
                  '@${user.username} • ${user.role.label}'
                  '${user.phone.trim().isEmpty ? '' : ' • ${user.phone}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (MediaQuery.sizeOf(context).width >= 720)
            Text(
              'Créé le ${formatDate(user.createdAt)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 9.5,
              ),
            ),
          const SizedBox(width: 10),
          StatusChip(
            label: user.active ? 'Actif' : 'Suspendu',
            color: user.active ? AppColors.green : AppColors.rose,
            dense: true,
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                case 'password':
                  onPassword();
                case 'toggle':
                  onToggle?.call();
                case 'delete':
                  onDelete?.call();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined, size: 18),
                  title: Text('Modifier'),
                ),
              ),
              const PopupMenuItem(
                value: 'password',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.password_rounded, size: 18),
                  title: Text('Réinitialiser le mot de passe'),
                ),
              ),
              if (canManage && onToggle != null)
                PopupMenuItem(
                  value: 'toggle',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      user.active
                          ? Icons.pause_circle_outline_rounded
                          : Icons.play_circle_outline_rounded,
                      size: 18,
                    ),
                    title: Text(
                      user.active ? 'Suspendre l’accès' : 'Réactiver l’accès',
                    ),
                  ),
                ),
              if (canManage && onDelete != null) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.rose,
                    ),
                    title: Text(
                      'Supprimer',
                      style: TextStyle(color: AppColors.rose),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role, required this.count});

  final UserRole role;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = _roleColor(role);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(_roleIcon(role), size: 18, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '$count actif(s)',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _roleColor(UserRole role) => switch (role) {
  UserRole.dg => AppColors.primary,
  UserRole.caissier => AppColors.green,
  UserRole.chefTravaux => AppColors.violet,
  UserRole.secretaire => AppColors.teal,
  UserRole.porteParole => AppColors.amber,
  UserRole.formateur => AppColors.cyan,
  UserRole.technicien => AppColors.blue,
  UserRole.vendeur => AppColors.rose,
  UserRole.autre => AppColors.slate,
};

IconData _roleIcon(UserRole role) => switch (role) {
  UserRole.dg => Icons.workspace_premium_rounded,
  UserRole.caissier => Icons.point_of_sale_rounded,
  UserRole.chefTravaux => Icons.engineering_rounded,
  UserRole.secretaire => Icons.description_rounded,
  UserRole.porteParole => Icons.campaign_rounded,
  UserRole.formateur => Icons.school_rounded,
  UserRole.technicien => Icons.build_rounded,
  UserRole.vendeur => Icons.storefront_rounded,
  UserRole.autre => Icons.person_rounded,
};

class _UserFormDialog extends StatefulWidget {
  const _UserFormDialog({this.user});

  final AppUser? user;

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _phone;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late UserRole _role;
  late bool _active;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _name = TextEditingController(text: user?.name ?? '');
    _username = TextEditingController(text: user?.username ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _role = user?.role ?? UserRole.caissier;
    _active = user?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    if (widget.user == null && _password.text.trim().length < 4) {
      setState(
        () => _error = 'Le mot de passe doit contenir au moins 4 caractères.',
      );
      return;
    }
    try {
      if (widget.user == null) {
        store.addUser(
          name: _name.text,
          username: _username.text,
          password: _password.text,
          role: _role,
          phone: _phone.text,
        );
      } else {
        final existing = widget.user!;
        store.updateUser(
          existing.copyWith(
            name: _name.text.trim(),
            username: _username.text.trim(),
            role: _role,
            phone: _phone.text.trim(),
            active: _active,
          ),
          newPassword: _password.text.trim().isEmpty ? null : _password.text,
        );
      }
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.user == null;
    final isAdmin = context.watch<AppStore>().isAdmin;
    return AppDialog(
      title: isNew
          ? 'Nouvel utilisateur'
          : isAdmin
          ? 'Modifier l’utilisateur'
          : 'Ma fiche personnel',
      subtitle: isAdmin
          ? 'Le rôle détermine les modules et services accessibles.'
          : 'Vous pouvez modifier vos informations et votre mot de passe. Le rôle est géré par la Direction.',
      maxWidth: 680,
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
          FormGrid(
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom complet *',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _username,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Identifiant *',
                  prefixIcon: Icon(Icons.alternate_email_rounded, size: 19),
                ),
              ),
              if (isAdmin)
                AppDropdown<UserRole>(
                  label: 'Rôle',
                  icon: Icons.work_outline_rounded,
                  value: _role,
                  items: [
                    for (final role in UserRole.values)
                      DropdownMenuItem(value: role, child: Text(role.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _role = value);
                  },
                )
              else
                LabelValue(
                  label: 'Rôle',
                  value: _role.label,
                  icon: Icons.work_outline_rounded,
                ),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: Icon(Icons.phone_outlined, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormGrid(
            children: [
              TextField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: isNew ? 'Mot de passe *' : 'Nouveau mot de passe',
                  helperText: isNew
                      ? 'Au moins 4 caractères'
                      : 'Laisser vide pour conserver',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _confirm,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmer le mot de passe',
                  prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
                ),
              ),
            ],
          ),
          if (!isNew && isAdmin) ...[
            const SizedBox(height: 6),
            SwitchListTile(
              value: _active,
              contentPadding: EdgeInsets.zero,
              title: const Text('Compte actif'),
              subtitle: const Text(
                'Un compte suspendu ne peut plus se connecter.',
              ),
              onChanged: (value) => setState(() => _active = value),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            InfoBanner(
              message: _error!,
              color: Theme.of(context).colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.user});

  final AppUser user;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _save() {
    if (_password.text.trim().length < 4) {
      setState(
        () => _error = 'Le mot de passe doit contenir au moins 4 caractères.',
      );
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    try {
      context.read<AppStore>().updateUser(
        widget.user,
        newPassword: _password.text,
      );
      Navigator.of(context).pop(true);
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Réinitialiser le mot de passe',
      subtitle: widget.user.name,
      maxWidth: 480,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.password_rounded, size: 18),
          label: const Text('Mettre à jour'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _password,
            autofocus: true,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Nouveau mot de passe *',
              prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirm,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirmer *',
              prefixIcon: Icon(Icons.lock_outline_rounded, size: 19),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              message: _error!,
              color: Theme.of(context).colorScheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}
