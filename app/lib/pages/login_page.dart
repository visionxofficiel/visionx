import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/app_store.dart';
import '../widgets/common.dart';

class _DemoAccount {
  const _DemoAccount(this.username, this.label);

  final String username;
  final String label;
}

const _demoAccounts = <_DemoAccount>[
  _DemoAccount('dg', 'DG'),
  _DemoAccount('caisse', 'Caissier'),
  _DemoAccount('travaux', 'Chef des travaux'),
  _DemoAccount('secretariat', 'Secrétariat'),
  _DemoAccount('communication', 'Porte-parole'),
];

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final username = _username.text.trim();
    final password = _password.text;
    if (username.isEmpty || password.isEmpty) {
      setState(
        () => _error = 'Saisissez votre identifiant et votre mot de passe.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final ok = await context.read<AppStore>().login(username, password);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!ok) {
        _error = 'Identifiants incorrects ou compte désactivé.';
      }
    });
  }

  void _fill(_DemoAccount account) {
    setState(() {
      _username.text = account.username;
      _password.text = 'visionx';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;
          if (wide) {
            return Row(
              children: [
                const Expanded(flex: 54, child: _BrandPanel()),
                Expanded(flex: 46, child: _buildForm(context, compact: false)),
              ],
            );
          }
          return SingleChildScrollView(
            child: Column(
              children: [
                const _MobileBrandHeader(),
                _buildForm(context, compact: true),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, {required bool compact}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 20 : 56,
              vertical: compact ? 28 : 40,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!compact) ...[
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              'assets/visionx-mark.png',
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 34,
                                height: 34,
                                color: AppColors.primary,
                                alignment: Alignment.center,
                                child: const Text(
                                  'VX',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          const Text(
                            'VISIONX',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 38),
                    ],
                    Text(
                      'Bienvenue.',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Connectez-vous à votre espace de gestion VisionX.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_error != null) ...[
                      InfoBanner(
                        message: _error!,
                        color: AppColors.rose,
                        icon: Icons.lock_outline_rounded,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextField(
                      controller: _username,
                      enabled: !_loading,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'Identifiant',
                        hintText: 'Ex. dg',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 13),
                    TextField(
                      controller: _password,
                      enabled: !_loading,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _loading ? null : _submit(),
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Afficher' : 'Masquer',
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Se connecter'),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.key_rounded,
                                size: 15,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Comptes de démonstration',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'mot de passe : visionx',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final account in _demoAccounts)
                                ActionChip(
                                  label: Text(
                                    '${account.label} (${account.username})',
                                    style: const TextStyle(fontSize: 10.5),
                                  ),
                                  onPressed: _loading
                                      ? null
                                      : () => _fill(account),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Tous les membres de l’équipe ont accès aux mêmes modules. '
                      'Chaque action est horodatée et enregistrée dans le journal d’activité.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
                        fontSize: 10.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'VisionX • Gestion intégrée • v1.0',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                        fontSize: 9.5,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF02050C), Color(0xFF061A38), Color(0xFF0A2B5C)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -80,
            child: _Glow(
              size: 360,
              color: AppColors.primary.withValues(alpha: 0.22),
            ),
          ),
          Positioned(
            bottom: -160,
            left: -100,
            child: _Glow(
              size: 420,
              color: AppColors.cyan.withValues(alpha: 0.13),
            ),
          ),
          Positioned(
            top: 150,
            right: 80,
            child: _Glow(
              size: 150,
              color: AppColors.teal.withValues(alpha: 0.12),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(46),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/visionx-mark.png',
                          height: 46,
                          width: 46,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const _BrandMark(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'VISIONX',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                          ),
                          Text(
                            'Centre multiservices',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 10.5,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'Toute votre activité,\nsous contrôle.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: const Text(
                      'Impression, formations, développement et vente de matériel : '
                      'un seul logiciel pour piloter les commandes, la caisse, le stock '
                      'et la relation client.',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _Feature(
                        icon: Icons.print_rounded,
                        label: 'Impression & bureautique',
                      ),
                      _Feature(icon: Icons.school_rounded, label: 'Formations'),
                      _Feature(
                        icon: Icons.code_rounded,
                        label: 'Sites & applications',
                      ),
                      _Feature(
                        icon: Icons.devices_other_rounded,
                        label: 'Vente de matériel',
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      _Dot(color: AppColors.teal),
                      const SizedBox(width: 8),
                      const Text(
                        'Données locales • Journal d’audit • Rapports PDF',
                        style: TextStyle(color: Colors.white38, fontSize: 10.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '© 2026 VisionX. Tous droits réservés.',
                    style: TextStyle(color: Colors.white24, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileBrandHeader extends StatelessWidget {
  const _MobileBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF02050C), Color(0xFF071B3A)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/visionx-mark.png',
                    height: 40,
                    width: 40,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _BrandMark(),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'VISIONX',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.5,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Toute votre activité,\nsous contrôle.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                height: 1.12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Impression • Formations • Digital • Matériel',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 46,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.cyan],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: const Text(
        'VX',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.cyan),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
