import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/access.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

class MarketingPage extends StatefulWidget {
  const MarketingPage({super.key});

  @override
  State<MarketingPage> createState() => _MarketingPageState();
}

class _MarketingPageState extends State<MarketingPage> {
  int _tab = 0;

  static const _tabs = [
    'Comptes & pages',
    'Publications',
    'Campagnes',
    'Moyens de communication',
  ];

  Future<void> _openNew(AppStore store) async {
    final dialog = switch (_tab) {
      0 => const _SocialAccountDialog(),
      1 => const _SocialPostDialog(),
      2 => const _CampaignDialog(),
      _ => const _ChannelDialog(),
    };
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => dialog,
    );
    if (saved == true && mounted) {
      showAppSnack(context, 'Enregistré. L’action figure dans le journal.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    if (!store.can(AppModule.marketing)) {
      return const AppPage(
        children: [
          PageHeader(
            title: 'Marketing & réseaux sociaux',
            subtitle:
                'Module réservé à la Direction, aux Travaux et à la Communication.',
          ),
          AppCard(
            child: EmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Accès non autorisé',
              message: 'Votre profil ne dispose pas du module Marketing.',
            ),
          ),
        ],
      );
    }

    final accounts = store.sortedSocialAccounts;
    final posts = store.sortedSocialPosts;
    final campaigns = store.sortedCampaigns;
    final channels = store.sortedCommunicationChannels;

    return AppPage(
      children: [
        PageHeader(
          title: 'Marketing & réseaux sociaux',
          subtitle:
              'Comptes, pages, publications, campagnes et moyens de communication. Chaque action est tracée.',
          actions: [
            FilledButton.icon(
              onPressed: () => _openNew(store),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(switch (_tab) {
                0 => 'Nouveau compte',
                1 => 'Nouvelle publication',
                2 => 'Nouvelle campagne',
                _ => 'Nouveau moyen',
              }),
            ),
          ],
        ),
        const InfoBanner(
          message:
              'Les comptes sociaux sont gérés ici comme registre officiel. Le branchement OAuth direct (publication automatique) sera activé dès réception des identifiants des plateformes.',
          icon: Icons.campaign_outlined,
          color: AppColors.violet,
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          minItemWidth: 210,
          children: [
            StatCard(
              label: 'Comptes connectés',
              value: '${store.connectedSocialAccounts} / ${accounts.length}',
              icon: Icons.link_rounded,
              color: AppColors.primary,
              caption: 'Pages et profils officiels',
              onTap: () => setState(() => _tab = 0),
            ),
            StatCard(
              label: 'Abonnés cumulés',
              value: formatNumber(store.totalSocialFollowers),
              icon: Icons.groups_rounded,
              color: AppColors.teal,
              caption: 'Audience déclarée',
              onTap: () => setState(() => _tab = 0),
            ),
            StatCard(
              label: 'Publications à venir',
              value: '${store.upcomingSocialPostsCount}',
              icon: Icons.schedule_send_rounded,
              color: AppColors.amber,
              caption: 'Idées, rédactions et programmées',
              onTap: () => setState(() => _tab = 1),
            ),
            StatCard(
              label: 'Campagnes actives',
              value: '${store.activeCampaignsCount}',
              icon: Icons.rocket_launch_rounded,
              color: AppColors.violet,
              caption: 'Actions en cours',
              onTap: () => setState(() => _tab = 2),
            ),
          ],
        ),
        const SizedBox(height: 18),
        PillTabs(
          labels: _tabs,
          selected: _tab,
          onChanged: (index) => setState(() => _tab = index),
        ),
        const SizedBox(height: 16),
        switch (_tab) {
          0 => _AccountsView(accounts: accounts),
          1 => _PostsView(posts: posts),
          2 => _CampaignsView(campaigns: campaigns),
          _ => _ChannelsView(channels: channels),
        },
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Comptes & pages
// ---------------------------------------------------------------------------

class _AccountsView extends StatelessWidget {
  const _AccountsView({required this.accounts});

  final List<SocialAccount> accounts;

  @override
  Widget build(BuildContext context) {
    if (accounts.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.public_rounded,
          title: 'Aucun compte social',
          message:
              'Ajoutez la page Facebook, Instagram ou LinkedIn de VisionX.',
        ),
      );
    }
    return ResponsiveGrid(
      minItemWidth: 300,
      children: [
        for (final account in accounts) _AccountCard(account: account),
      ],
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account});

  final SocialAccount account;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _platformColor(account.platform);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_platformIcon(account.platform), color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.accountName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      account.platform.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _cardMenu(
                context,
                onEdit: () => _edit(context),
                onDelete: () => _delete(context),
              ),
            ],
          ),
          if (account.pageName.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              account.pageName,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          StatusChip(
            label: account.status.label,
            color: _accountStatusColor(account.status),
            dense: true,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniInfo(
                icon: Icons.groups_outlined,
                text: '${formatNumber(account.followers)} abonnés',
              ),
              _MiniInfo(
                icon: Icons.trending_up_rounded,
                text: '${account.engagementRate.toStringAsFixed(1)} %',
              ),
              if (account.manager.isNotEmpty)
                _MiniInfo(
                  icon: Icons.person_outline_rounded,
                  text: account.manager,
                ),
            ],
          ),
          if (account.url.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              account.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.primary,
              ),
            ),
          ],
          if (account.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              account.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _SocialAccountDialog(account: account),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le compte',
      message: 'Retirer ${account.accountName} du registre marketing ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().deleteSocialAccount(account.id);
    showAppSnack(context, 'Compte supprimé.');
  }
}

// ---------------------------------------------------------------------------
// Publications
// ---------------------------------------------------------------------------

class _PostsView extends StatelessWidget {
  const _PostsView({required this.posts});

  final List<SocialPost> posts;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.edit_note_rounded,
          title: 'Aucune publication',
          message:
              'Planifiez les prochaines publications et suivez leur validation.',
        ),
      );
    }
    return Column(
      children: [
        for (final post in posts) ...[
          _PostCard(post: post),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});

  final SocialPost post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _platformIcon(post.platform),
                color: _platformColor(post.platform),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  post.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusChip(
                label: post.status.label,
                color: _postStatusColor(post.status),
                dense: true,
              ),
              _cardMenu(
                context,
                onEdit: () => _edit(context),
                onDelete: () => _delete(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _MiniInfo(
                icon: Icons.calendar_today_outlined,
                text: post.scheduledAt == null
                    ? 'Date à définir'
                    : formatDateTime(post.scheduledAt!),
              ),
              if (post.assignedTo.isNotEmpty)
                _MiniInfo(
                  icon: Icons.person_outline_rounded,
                  text: post.assignedTo,
                ),
              if (post.link.isNotEmpty)
                _MiniInfo(icon: Icons.link_rounded, text: post.link),
            ],
          ),
          if (post.content.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              post.content,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _SocialPostDialog(post: post),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la publication',
      message: 'Supprimer « ${post.title} » ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().deleteSocialPost(post.id);
    showAppSnack(context, 'Publication supprimée.');
  }
}

// ---------------------------------------------------------------------------
// Campagnes
// ---------------------------------------------------------------------------

class _CampaignsView extends StatelessWidget {
  const _CampaignsView({required this.campaigns});

  final List<MarketingCampaign> campaigns;

  @override
  Widget build(BuildContext context) {
    if (campaigns.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.rocket_launch_rounded,
          title: 'Aucune campagne',
          message:
              'Créez une campagne pour suivre le budget, les canaux et les résultats.',
        ),
      );
    }
    return ResponsiveGrid(
      minItemWidth: 320,
      children: [
        for (final campaign in campaigns) _CampaignCard(campaign: campaign),
      ],
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign});

  final MarketingCampaign campaign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  campaign.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusChip(
                label: campaign.status.label,
                color: _campaignStatusColor(campaign.status),
                dense: true,
              ),
              _cardMenu(
                context,
                onEdit: () => _edit(context),
                onDelete: () => _delete(context),
              ),
            ],
          ),
          if (campaign.objective.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              campaign.objective,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniInfo(
                icon: Icons.payments_outlined,
                text: formatMoney(
                  campaign.budget,
                  symbol: context.read<AppStore>().settings.currencySymbol,
                ),
              ),
              if (campaign.startDate != null)
                _MiniInfo(
                  icon: Icons.event_outlined,
                  text: formatDate(campaign.startDate),
                ),
              if (campaign.endDate != null)
                _MiniInfo(
                  icon: Icons.event_available_outlined,
                  text: formatDate(campaign.endDate),
                ),
            ],
          ),
          if (campaign.channels.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final channel in campaign.channels)
                  StatusChip(
                    label: channel,
                    color: AppColors.blue,
                    dense: true,
                  ),
              ],
            ),
          ],
          if (campaign.results.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Résultats : ${campaign.results}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (campaign.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              campaign.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _CampaignDialog(campaign: campaign),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la campagne',
      message: 'Supprimer « ${campaign.name} » ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().deleteCampaign(campaign.id);
    showAppSnack(context, 'Campagne supprimée.');
  }
}

// ---------------------------------------------------------------------------
// Moyens de communication
// ---------------------------------------------------------------------------

class _ChannelsView extends StatelessWidget {
  const _ChannelsView({required this.channels});

  final List<CommunicationChannel> channels;

  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.contact_phone_rounded,
          title: 'Aucun moyen de communication',
          message:
              'Ajoutez les lignes téléphoniques, e-mails, affiches et canaux officiels.',
        ),
      );
    }
    return ResponsiveGrid(
      minItemWidth: 280,
      children: [
        for (final channel in channels) _ChannelCard(channel: channel),
      ],
    );
  }
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({required this.channel});

  final CommunicationChannel channel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = channel.active ? AppColors.teal : AppColors.slate;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_channelIcon(channel.type), color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      channel.type.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _cardMenu(
                context,
                onEdit: () => _edit(context),
                onDelete: () => _delete(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StatusChip(
            label: channel.active ? 'Actif' : 'Inactif',
            color: color,
            dense: true,
          ),
          if (channel.value.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              channel.value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (channel.responsible.isNotEmpty) ...[
            const SizedBox(height: 6),
            _MiniInfo(
              icon: Icons.person_outline_rounded,
              text: 'Responsable : ${channel.responsible}',
            ),
          ],
          if (channel.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              channel.notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => _ChannelDialog(channel: channel),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer le moyen',
      message: 'Supprimer « ${channel.name} » ?',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed || !context.mounted) return;
    context.read<AppStore>().deleteCommunicationChannel(channel.id);
    showAppSnack(context, 'Moyen de communication supprimé.');
  }
}

// ---------------------------------------------------------------------------
// Dialogues
// ---------------------------------------------------------------------------

class _SocialAccountDialog extends StatefulWidget {
  const _SocialAccountDialog({this.account});

  final SocialAccount? account;

  @override
  State<_SocialAccountDialog> createState() => _SocialAccountDialogState();
}

class _SocialAccountDialogState extends State<_SocialAccountDialog> {
  late final TextEditingController _name;
  late final TextEditingController _page;
  late final TextEditingController _url;
  late final TextEditingController _manager;
  late final TextEditingController _followers;
  late final TextEditingController _engagement;
  late final TextEditingController _notes;
  late SocialPlatform _platform;
  late SocialAccountStatus _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _name = TextEditingController(text: account?.accountName ?? '');
    _page = TextEditingController(text: account?.pageName ?? '');
    _url = TextEditingController(text: account?.url ?? '');
    _manager = TextEditingController(text: account?.manager ?? '');
    _followers = TextEditingController(
      text: account == null || account.followers == 0
          ? ''
          : '${account.followers}',
    );
    _engagement = TextEditingController(
      text: account == null || account.engagementRate == 0
          ? ''
          : '${account.engagementRate}',
    );
    _notes = TextEditingController(text: account?.notes ?? '');
    _platform = account?.platform ?? SocialPlatform.facebook;
    _status = account?.status ?? SocialAccountStatus.aConnecter;
  }

  @override
  void dispose() {
    _name.dispose();
    _page.dispose();
    _url.dispose();
    _manager.dispose();
    _followers.dispose();
    _engagement.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    try {
      if (widget.account == null) {
        store.addSocialAccount(
          platform: _platform,
          accountName: _name.text,
          pageName: _page.text,
          url: _url.text,
          manager: _manager.text,
          status: _status,
          followers: int.tryParse(_followers.text.trim()) ?? 0,
          engagementRate:
              double.tryParse(_engagement.text.trim().replaceAll(',', '.')) ??
              0,
          notes: _notes.text,
        );
      } else {
        store.updateSocialAccount(
          widget.account!.copyWith(
            platform: _platform,
            accountName: _name.text.trim(),
            pageName: _page.text.trim(),
            url: _url.text.trim(),
            manager: _manager.text.trim(),
            status: _status,
            followers: int.tryParse(_followers.text.trim()) ?? 0,
            engagementRate:
                double.tryParse(_engagement.text.trim().replaceAll(',', '.')) ??
                0,
            notes: _notes.text.trim(),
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
    final isNew = widget.account == null;
    return AppDialog(
      title: isNew ? 'Nouveau compte social' : 'Modifier le compte social',
      subtitle: 'Page ou profil officiel de VisionX.',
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
              AppDropdown<SocialPlatform>(
                label: 'Plateforme',
                icon: Icons.public_rounded,
                value: _platform,
                items: [
                  for (final platform in SocialPlatform.values)
                    DropdownMenuItem(
                      value: platform,
                      child: Text(platform.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _platform = value);
                },
              ),
              TextField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nom du compte ou de la page *',
                  prefixIcon: Icon(Icons.alternate_email_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _page,
                decoration: const InputDecoration(
                  labelText: 'Nom affiché / page',
                  prefixIcon: Icon(Icons.badge_outlined, size: 19),
                ),
              ),
              AppDropdown<SocialAccountStatus>(
                label: 'État de connexion',
                icon: Icons.link_rounded,
                value: _status,
                items: [
                  for (final status in SocialAccountStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Lien de la page',
                  prefixIcon: Icon(Icons.link_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _manager,
                decoration: const InputDecoration(
                  labelText: 'Responsable interne',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _followers,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Abonnés',
                  prefixIcon: Icon(Icons.groups_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _engagement,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Taux d’engagement (%)',
                  prefixIcon: Icon(Icons.trending_up_rounded, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notes,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
          ),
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

class _SocialPostDialog extends StatefulWidget {
  const _SocialPostDialog({this.post});

  final SocialPost? post;

  @override
  State<_SocialPostDialog> createState() => _SocialPostDialogState();
}

class _SocialPostDialogState extends State<_SocialPostDialog> {
  late final TextEditingController _title;
  late final TextEditingController _content;
  late final TextEditingController _assigned;
  late final TextEditingController _link;
  late SocialPlatform _platform;
  late SocialPostStatus _status;
  DateTime? _scheduledAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final post = widget.post;
    _title = TextEditingController(text: post?.title ?? '');
    _content = TextEditingController(text: post?.content ?? '');
    _assigned = TextEditingController(text: post?.assignedTo ?? '');
    _link = TextEditingController(text: post?.link ?? '');
    _platform = post?.platform ?? SocialPlatform.facebook;
    _status = post?.status ?? SocialPostStatus.idee;
    _scheduledAt = post?.scheduledAt;
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _assigned.dispose();
    _link.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    try {
      if (widget.post == null) {
        store.addSocialPost(
          title: _title.text,
          content: _content.text,
          platform: _platform,
          scheduledAt: _scheduledAt,
          status: _status,
          assignedTo: _assigned.text,
          link: _link.text,
        );
      } else {
        store.updateSocialPost(
          widget.post!.copyWith(
            title: _title.text.trim(),
            content: _content.text.trim(),
            platform: _platform,
            scheduledAt: _scheduledAt,
            status: _status,
            assignedTo: _assigned.text.trim(),
            link: _link.text.trim(),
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
    final isNew = widget.post == null;
    return AppDialog(
      title: isNew ? 'Nouvelle publication' : 'Modifier la publication',
      subtitle: 'Préparez le contenu, la plateforme et la date de diffusion.',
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
                controller: _title,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Titre *',
                  prefixIcon: Icon(Icons.title_rounded, size: 19),
                ),
              ),
              AppDropdown<SocialPlatform>(
                label: 'Plateforme',
                icon: Icons.public_rounded,
                value: _platform,
                items: [
                  for (final platform in SocialPlatform.values)
                    DropdownMenuItem(
                      value: platform,
                      child: Text(platform.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _platform = value);
                },
              ),
              AppDropdown<SocialPostStatus>(
                label: 'Statut',
                icon: Icons.flag_outlined,
                value: _status,
                items: [
                  for (final status in SocialPostStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              AppDateField(
                label: 'Date de diffusion',
                value: _scheduledAt,
                onChanged: (value) => setState(() => _scheduledAt = value),
              ),
              TextField(
                controller: _assigned,
                decoration: const InputDecoration(
                  labelText: 'Rédacteur / responsable',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Lien (après publication)',
                  prefixIcon: Icon(Icons.link_rounded, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _content,
            maxLines: 5,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Contenu',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
          ),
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

class _CampaignDialog extends StatefulWidget {
  const _CampaignDialog({this.campaign});

  final MarketingCampaign? campaign;

  @override
  State<_CampaignDialog> createState() => _CampaignDialogState();
}

class _CampaignDialogState extends State<_CampaignDialog> {
  late final TextEditingController _name;
  late final TextEditingController _objective;
  late final TextEditingController _budget;
  late final TextEditingController _channels;
  late final TextEditingController _results;
  late final TextEditingController _notes;
  late CampaignStatus _status;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final campaign = widget.campaign;
    _name = TextEditingController(text: campaign?.name ?? '');
    _objective = TextEditingController(text: campaign?.objective ?? '');
    _budget = TextEditingController(
      text: campaign == null ? '' : '${campaign.budget}',
    );
    _channels = TextEditingController(
      text: campaign?.channels.join(', ') ?? '',
    );
    _results = TextEditingController(text: campaign?.results ?? '');
    _notes = TextEditingController(text: campaign?.notes ?? '');
    _status = campaign?.status ?? CampaignStatus.planifiee;
    _startDate = campaign?.startDate;
    _endDate = campaign?.endDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _objective.dispose();
    _budget.dispose();
    _channels.dispose();
    _results.dispose();
    _notes.dispose();
    super.dispose();
  }

  List<String> get _channelList => _channels.text
      .split(RegExp(r'[,;]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  void _save() {
    final store = context.read<AppStore>();
    try {
      final budget =
          double.tryParse(_budget.text.trim().replaceAll(',', '.')) ?? 0;
      if (widget.campaign == null) {
        store.addCampaign(
          name: _name.text,
          objective: _objective.text,
          budget: budget,
          startDate: _startDate,
          endDate: _endDate,
          status: _status,
          channels: _channelList,
          results: _results.text,
          notes: _notes.text,
        );
      } else {
        store.updateCampaign(
          widget.campaign!.copyWith(
            name: _name.text.trim(),
            objective: _objective.text.trim(),
            budget: budget,
            startDate: _startDate,
            endDate: _endDate,
            status: _status,
            channels: _channelList,
            results: _results.text.trim(),
            notes: _notes.text.trim(),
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
    final isNew = widget.campaign == null;
    return AppDialog(
      title: isNew ? 'Nouvelle campagne' : 'Modifier la campagne',
      subtitle: 'Budget, canaux, période et résultats.',
      maxWidth: 700,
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
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nom de la campagne *',
                  prefixIcon: Icon(Icons.campaign_rounded, size: 19),
                ),
              ),
              AppDropdown<CampaignStatus>(
                label: 'Statut',
                icon: Icons.flag_outlined,
                value: _status,
                items: [
                  for (final status in CampaignStatus.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _status = value);
                },
              ),
              TextField(
                controller: _budget,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Budget',
                  prefixIcon: Icon(Icons.payments_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _channels,
                decoration: const InputDecoration(
                  labelText: 'Canaux (séparés par des virgules)',
                  prefixIcon: Icon(Icons.hub_outlined, size: 19),
                ),
              ),
              AppDateField(
                label: 'Début',
                value: _startDate,
                onChanged: (value) => setState(() => _startDate = value),
              ),
              AppDateField(
                label: 'Fin',
                value: _endDate,
                onChanged: (value) => setState(() => _endDate = value),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _objective,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Objectif',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.flag_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _results,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Résultats obtenus',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.insights_rounded, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _notes,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
          ),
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

class _ChannelDialog extends StatefulWidget {
  const _ChannelDialog({this.channel});

  final CommunicationChannel? channel;

  @override
  State<_ChannelDialog> createState() => _ChannelDialogState();
}

class _ChannelDialogState extends State<_ChannelDialog> {
  late final TextEditingController _name;
  late final TextEditingController _value;
  late final TextEditingController _responsible;
  late final TextEditingController _notes;
  late CommunicationChannelType _type;
  late bool _active;
  String? _error;

  @override
  void initState() {
    super.initState();
    final channel = widget.channel;
    _name = TextEditingController(text: channel?.name ?? '');
    _value = TextEditingController(text: channel?.value ?? '');
    _responsible = TextEditingController(text: channel?.responsible ?? '');
    _notes = TextEditingController(text: channel?.notes ?? '');
    _type = channel?.type ?? CommunicationChannelType.telephone;
    _active = channel?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    _responsible.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    try {
      if (widget.channel == null) {
        store.addCommunicationChannel(
          name: _name.text,
          type: _type,
          value: _value.text,
          responsible: _responsible.text,
          active: _active,
          notes: _notes.text,
        );
      } else {
        store.updateCommunicationChannel(
          widget.channel!.copyWith(
            name: _name.text.trim(),
            type: _type,
            value: _value.text.trim(),
            responsible: _responsible.text.trim(),
            active: _active,
            notes: _notes.text.trim(),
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
    final isNew = widget.channel == null;
    return AppDialog(
      title: isNew ? 'Nouveau moyen de communication' : 'Modifier le moyen',
      subtitle: 'Canal officiel utilisé pour joindre et informer les clients.',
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
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nom *',
                  prefixIcon: Icon(Icons.label_outline_rounded, size: 19),
                ),
              ),
              AppDropdown<CommunicationChannelType>(
                label: 'Type',
                icon: Icons.category_outlined,
                value: _type,
                items: [
                  for (final type in CommunicationChannelType.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              TextField(
                controller: _value,
                decoration: const InputDecoration(
                  labelText: 'Coordonnées / lien',
                  prefixIcon: Icon(Icons.contact_phone_outlined, size: 19),
                ),
              ),
              TextField(
                controller: _responsible,
                decoration: const InputDecoration(
                  labelText: 'Responsable',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            value: _active,
            contentPadding: EdgeInsets.zero,
            title: const Text('Canal actif'),
            subtitle: const Text('Décochez pour archiver sans supprimer.'),
            onChanged: (value) => setState(() => _active = value),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _notes,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes_rounded, size: 19),
            ),
          ),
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

// ---------------------------------------------------------------------------
// Éléments partagés
// ---------------------------------------------------------------------------

Widget _cardMenu(
  BuildContext context, {
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) {
  return PopupMenuButton<String>(
    tooltip: 'Actions',
    onSelected: (value) {
      if (value == 'edit') onEdit();
      if (value == 'delete') onDelete();
    },
    itemBuilder: (context) => const [
      PopupMenuItem(
        value: 'edit',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.edit_outlined, size: 18),
          title: Text('Modifier'),
        ),
      ),
      PopupMenuDivider(),
      PopupMenuItem(
        value: 'delete',
        child: ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            Icons.delete_outline_rounded,
            size: 18,
            color: AppColors.rose,
          ),
          title: Text('Supprimer', style: TextStyle(color: AppColors.rose)),
        ),
      ),
    ],
  );
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

IconData _platformIcon(SocialPlatform platform) => switch (platform) {
  SocialPlatform.facebook => Icons.facebook_rounded,
  SocialPlatform.instagram => Icons.camera_alt_rounded,
  SocialPlatform.whatsapp => Icons.chat_rounded,
  SocialPlatform.linkedin => Icons.work_rounded,
  SocialPlatform.tiktok => Icons.music_note_rounded,
  SocialPlatform.x => Icons.close_rounded,
  SocialPlatform.youtube => Icons.play_circle_fill_rounded,
  SocialPlatform.autre => Icons.public_rounded,
};

Color _platformColor(SocialPlatform platform) => switch (platform) {
  SocialPlatform.facebook => AppColors.primary,
  SocialPlatform.instagram => AppColors.rose,
  SocialPlatform.whatsapp => AppColors.green,
  SocialPlatform.linkedin => AppColors.blue,
  SocialPlatform.tiktok => AppColors.violet,
  SocialPlatform.x => AppColors.slate,
  SocialPlatform.youtube => AppColors.rose,
  SocialPlatform.autre => AppColors.slate,
};

Color _accountStatusColor(SocialAccountStatus status) => switch (status) {
  SocialAccountStatus.connecte => AppColors.green,
  SocialAccountStatus.aConnecter => AppColors.amber,
  SocialAccountStatus.suspendu => AppColors.rose,
};

Color _postStatusColor(SocialPostStatus status) => switch (status) {
  SocialPostStatus.idee => AppColors.slate,
  SocialPostStatus.redaction => AppColors.blue,
  SocialPostStatus.validation => AppColors.amber,
  SocialPostStatus.programme => AppColors.cyan,
  SocialPostStatus.publie => AppColors.green,
  SocialPostStatus.annule => AppColors.rose,
};

Color _campaignStatusColor(CampaignStatus status) => switch (status) {
  CampaignStatus.planifiee => AppColors.blue,
  CampaignStatus.active => AppColors.green,
  CampaignStatus.enPause => AppColors.amber,
  CampaignStatus.terminee => AppColors.teal,
  CampaignStatus.annulee => AppColors.rose,
};

IconData _channelIcon(CommunicationChannelType type) => switch (type) {
  CommunicationChannelType.telephone => Icons.phone_rounded,
  CommunicationChannelType.email => Icons.mail_outline_rounded,
  CommunicationChannelType.whatsapp => Icons.chat_rounded,
  CommunicationChannelType.siteWeb => Icons.language_rounded,
  CommunicationChannelType.radio => Icons.radio_rounded,
  CommunicationChannelType.television => Icons.tv_rounded,
  CommunicationChannelType.affiches => Icons.print_rounded,
  CommunicationChannelType.reseauxSociaux => Icons.share_rounded,
  CommunicationChannelType.autre => Icons.hub_outlined,
};
