import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/app_store.dart';
import '../widgets/common.dart';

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
    final card = Container(
      padding: EdgeInsets.all(compact ? 0 : 30),
      decoration: compact
          ? null
          : BoxDecoration(
              color: scheme.surface.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.55),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  blurRadius: 42,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact) ...[
              _Reveal(
                child: Row(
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
              ),
              const SizedBox(height: 32),
            ],
            _Reveal(
              delay: const Duration(milliseconds: 80),
              child: Text(
                'Bienvenue.',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
            ),
            const SizedBox(height: 7),
            _Reveal(
              delay: const Duration(milliseconds: 130),
              child: Text(
                'Connectez-vous à votre espace de gestion VisionX.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: _error == null
                  ? const SizedBox.shrink(key: ValueKey('login-ok'))
                  : Padding(
                      key: const ValueKey('login-error'),
                      padding: const EdgeInsets.only(bottom: 14),
                      child: InfoBanner(
                        message: _error!,
                        color: AppColors.rose,
                        icon: Icons.lock_outline_rounded,
                      ),
                    ),
            ),
            _Reveal(
              delay: const Duration(milliseconds: 180),
              child: TextField(
                controller: _username,
                enabled: !_loading,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(
                  labelText: 'Identifiant',
                  hintText: 'Votre identifiant',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
            ),
            const SizedBox(height: 13),
            _Reveal(
              delay: const Duration(milliseconds: 230),
              child: TextField(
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
            ),
            const SizedBox(height: 18),
            _Reveal(
              delay: const Duration(milliseconds: 280),
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  ),
                  child: _loading
                      ? const SizedBox(
                          key: ValueKey('login-loading'),
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Row(
                          key: ValueKey('login-label'),
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Se connecter'),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _Reveal(
              delay: const Duration(milliseconds: 330),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: scheme.brightness == Brightness.dark ? 0.12 : 0.06,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Accès sécurisé',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Espace réservé aux membres de l’équipe VisionX. '
                            'Chaque action est horodatée et enregistrée.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _Reveal(
              delay: const Duration(milliseconds: 380),
              child: Text(
                'VisionX • Gestion intégrée • v1.0',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  fontSize: 9.5,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
              constraints: BoxConstraints(maxWidth: compact ? 430 : 500),
              child: _Reveal(
                duration: const Duration(milliseconds: 700),
                child: card,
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
            child: _FloatingGlow(
              size: 360,
              color: AppColors.primary.withValues(alpha: 0.22),
              drift: const Offset(0, 26),
              duration: const Duration(seconds: 9),
            ),
          ),
          Positioned(
            bottom: -160,
            left: -100,
            child: _FloatingGlow(
              size: 420,
              color: AppColors.cyan.withValues(alpha: 0.13),
              drift: const Offset(24, 0),
              duration: const Duration(seconds: 11),
            ),
          ),
          Positioned(
            top: 150,
            right: 80,
            child: _FloatingGlow(
              size: 150,
              color: AppColors.teal.withValues(alpha: 0.12),
              drift: const Offset(-16, 20),
              duration: const Duration(seconds: 7),
            ),
          ),
          const Positioned.fill(child: IgnorePointer(child: _MovingSheen())),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(46),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Reveal(
                    child: Row(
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
                  ),
                  const Spacer(),
                  const _Reveal(
                    delay: Duration(milliseconds: 120),
                    offset: Offset(0, 0.08),
                    child: Text(
                      'Toute votre activité,\nsous contrôle.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        height: 1.08,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(
                    delay: const Duration(milliseconds: 220),
                    child: ConstrainedBox(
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
                  ),
                  const SizedBox(height: 30),
                  const _Reveal(
                    delay: Duration(milliseconds: 320),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _Feature(
                          icon: Icons.print_rounded,
                          label: 'Impression & bureautique',
                        ),
                        _Feature(
                          icon: Icons.school_rounded,
                          label: 'Formations',
                        ),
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
                  ),
                  const Spacer(),
                  const _Reveal(
                    delay: Duration(milliseconds: 420),
                    child: Row(
                      children: [
                        _PulseDot(color: AppColors.teal),
                        SizedBox(width: 8),
                        Text(
                          'Données locales • Journal d’audit • Rapports PDF',
                          style: TextStyle(
                            color: Colors.white38,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const _Reveal(
                    delay: Duration(milliseconds: 470),
                    child: Text(
                      '© 2026 VisionX. Tous droits réservés.',
                      style: TextStyle(color: Colors.white24, fontSize: 10),
                    ),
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
        child: _Reveal(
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

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final value = Curves.easeInOut.transform(_controller.value);
        return Transform.scale(
          scale: 0.82 + value * 0.3,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: 0.55 + value * 0.45),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: value * 0.45),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Reveal extends StatefulWidget {
  const _Reveal({
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 650),
    this.offset = const Offset(0, 0.06),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _position;
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curve;
    _position = Tween<Offset>(
      begin: widget.offset,
      end: Offset.zero,
    ).animate(curve);
    _delay = Timer(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _position, child: widget.child),
    );
  }
}

class _FloatingGlow extends StatefulWidget {
  const _FloatingGlow({
    required this.size,
    required this.color,
    required this.drift,
    required this.duration,
  });

  final double size;
  final Color color;
  final Offset drift;
  final Duration duration;

  @override
  State<_FloatingGlow> createState() => _FloatingGlowState();
}

class _FloatingGlowState extends State<_FloatingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final value = Curves.easeInOut.transform(_controller.value);
        final shift = value * 2 - 1;
        return Transform.translate(
          offset: Offset(widget.drift.dx * shift, widget.drift.dy * shift),
          child: Transform.scale(scale: 1 + shift * 0.055, child: child),
        );
      },
      child: _Glow(size: widget.size, color: widget.color),
    );
  }
}

class _MovingSheen extends StatefulWidget {
  const _MovingSheen();

  @override
  State<_MovingSheen> createState() => _MovingSheenState();
}

class _MovingSheenState extends State<_MovingSheen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final value = _controller.value;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1.6 + value * 3.2, -0.8),
              end: Alignment(-0.6 + value * 3.2, 0.8),
              colors: [
                Colors.transparent,
                Colors.white.withValues(alpha: 0.035),
                Colors.transparent,
              ],
              stops: const [0.35, 0.5, 0.65],
            ),
          ),
        );
      },
    );
  }
}
