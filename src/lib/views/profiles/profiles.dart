import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/lili_subscription_watch.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/custom/custom.dart';
import 'package:fl_clash/views/profiles/extend/extend.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'add.dart';
import 'edit.dart';
import 'preview.dart';

Future<void> syncProfile(WidgetRef ref, Profile profile) async {
  await globalState.loadingRun(() async {
    await ref.read(profilesActionProvider.notifier).updateProfile(profile);
  }, tag: LoadingTag.profiles);
}

class ProfilesView extends ConsumerStatefulWidget {
  const ProfilesView({super.key, this.picker = false});

  /// Clears the bar and opens at the top, for switching profiles from a sheet.
  final bool picker;

  @override
  ConsumerState<ProfilesView> createState() => _ProfilesViewState();
}

class _ProfilesViewState extends ConsumerState<ProfilesView> {
  List<IconButtonData> _buildActions(List<Profile> profiles) {
    return profiles.isNotEmpty
        ? [
            IconButtonData(
              glyph: AppGlyphs.sync,
              onPressed: () => unawaited(
                ref.read(profilesActionProvider.notifier).updateProfiles(),
              ),
              tooltip: context.appLocalizations.update,
            ),
            IconButtonData(
              glyph: AppGlyphs.sort,
              onPressed: () {
                showNestedSheet(
                  context,
                  builder: (_) {
                    return ReorderableProfilesSheet(profiles: profiles);
                  },
                );
              },
              tooltip: context.appLocalizations.profilesSort,
            ),
          ]
        : [];
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (_, ref, _) {
        final appLocalizations = context.appLocalizations;
        final isLoading = ref.watch(loadingProvider(LoadingTag.profiles));
        final state = ref.watch(profilesStateProvider);
        final picker = widget.picker;
        return LiliGlassBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            isLoading: isLoading,
          title: picker ? appLocalizations.profiles : null,
          titleWidget: picker
              ? null
              : Text(
                  appLocalizations.profiles,
                  style: AppTextStyle.custom(
                    context,
                    size: 34,
                    leading: 41,
                    weight: FontWeight.w800,
                  ).copyWith(color: context.colorScheme.onSurface),
                ),
          iconActions: picker ? const [] : _buildActions(state.profiles),
          body: NullStatusSwitcher(
            isEmpty: state.profiles.isEmpty,
            nullStatus: NullStatus(
              label: appLocalizations.nullTip(appLocalizations.profiles),
              description: appLocalizations.nullProfileDesc,
              illustration: NullStatusIllustration.profile,
              action: AddProfileMenu(
                builder: (open) => _OutlinedPillButton(
                  label: '＋ ${appLocalizations.addProfile}',
                  onPressed: open,
                ),
              ),
            ),
            child: Builder(
              builder: (context) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    children: [
                      if (!picker)
                        _ProfilesHeader(count: state.profiles.length),
                      if (!picker)
                        _SubscriptionReminderBar(profiles: state.profiles),
                      Expanded(
                        child: _ProfilesList(
                          profiles: state.profiles,
                          currentProfileId: state.currentProfileId,
                          showActions: !picker,
                          topPadding: picker ? null : 16,
                        ),
                      ),
                      if (!picker)
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            10,
                            24,
                            16 + context.bottomInset,
                          ),
                          child: AddProfileMenu(
                            builder: (open) => _OutlinedPillButton(
                              label: '＋ ${appLocalizations.addProfile}',
                              expand: true,
                              onPressed: open,
                            ),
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
      },
    );
  }
}

/// 订阅低流量/临期提醒条：只要还有订阅处于风险就常驻显示（横幅是
/// 每日一次，这个不受去重限制），开关关着时整条隐藏。
/// 纯黑/纯白描边，不用彩色告警底。
class _SubscriptionReminderBar extends StatefulWidget {
  const _SubscriptionReminderBar({required this.profiles});

  final List<Profile> profiles;

  @override
  State<_SubscriptionReminderBar> createState() =>
      _SubscriptionReminderBarState();
}

class _SubscriptionReminderBarState extends State<_SubscriptionReminderBar> {
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadEnabled());
  }

  @override
  void didUpdateWidget(_SubscriptionReminderBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 从设置页切回来时父级会重建，顺手重读开关。
    unawaited(_loadEnabled());
  }

  Future<void> _loadEnabled() async {
    final enabled = await liliSubReminderEnabled();
    if (mounted && enabled != _enabled) {
      setState(() => _enabled = enabled);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    final warnings = liliSubscriptionWarnings(widget.profiles);
    if (warnings.isEmpty) return const SizedBox.shrink();
    final ink = context.colorScheme.onSurface;
    final warning = context.colorScheme.warning;
    final tone = LiliGlassTone.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(22),
        blur: 14,
        shadow: false,
        borderColor: tone.monochrome
            ? ink.withValues(alpha: 0.28)
            : warning.withValues(alpha: 0.45),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: warning.withValues(alpha: 0.16),
                border: Border.all(
                  color: warning.withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: warning.withValues(alpha: 0.28),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Text(
                '!',
                style: AppTextStyle.custom(
                  context,
                  size: 14,
                  leading: 16,
                  weight: FontWeight.w900,
                ).copyWith(color: warning),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    '订阅提醒',
                    style: AppTextStyle.callout
                        .of(context, emphasized: true)
                        .copyWith(color: ink),
                  ),
                  for (final warning in warnings)
                    Text(
                      warning.message,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: ink.opacity80),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The English subtitle on the left, the profile count in large thin
/// numerals on the right, under the page title.
class _ProfilesHeader extends StatelessWidget {
  const _ProfilesHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    final tone = LiliGlassTone.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(24, context.contentTopPadding, 24, 2),
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(22),
        blur: 14,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 16,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LiliGlowDot(size: 5, color: ink, glow: !tone.monochrome),
                  const SizedBox(width: 7),
                  Text(
                    'PROFILES',
                    maxLines: 1,
                    style: AppTextStyle.custom(
                      context,
                      size: 10,
                      leading: 13,
                      weight: FontWeight.w700,
                    ).copyWith(color: muted, letterSpacing: 4.4),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  context.appLocalizations.profiles,
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 10,
                    leading: 13,
                    weight: FontWeight.w700,
                  ).copyWith(color: muted, letterSpacing: 3),
                ),
                Text(
                  count.toString().padLeft(2, '0'),
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 30,
                    leading: 34,
                    weight: FontWeight.w200,
                  ).copyWith(color: ink),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The current profile stands first in its large outlined card; the rest
/// follow as outlined cards in their own order.
class _ProfilesList extends ConsumerStatefulWidget {
  const _ProfilesList({
    required this.profiles,
    required this.currentProfileId,
    required this.showActions,
    this.topPadding,
  });

  final List<Profile> profiles;
  final int? currentProfileId;
  final bool showActions;

  /// Null clears the app bar itself; set when a header already did.
  final double? topPadding;

  @override
  ConsumerState<_ProfilesList> createState() => _ProfilesListState();
}

class _ProfilesListState extends ConsumerState<_ProfilesList> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profiles = widget.profiles;
    final currentProfileId = widget.currentProfileId;
    final showActions = widget.showActions;
    final ordered = [
      for (final profile in profiles)
        if (profile.id == currentProfileId) profile,
      for (final profile in profiles)
        if (profile.id != currentProfileId) profile,
    ];
    return ArrivalCacheExtentBuilder(
      builder: (cacheExtent) => PrismListView(
        key: profilesStoreKey,
        controller: _controller,
        scrollCacheExtent: cacheExtent,
        padding: EdgeInsets.fromLTRB(
          24,
          widget.topPadding ?? context.contentTopPadding,
          24,
          showActions ? 16 : 16 + context.bottomInset,
        ),
        gap: 16,
        estimatedItemExtent: 120,
        itemCount: ordered.length,
        findChildIndexCallback: (key) {
          if (key case ValueKey<int>(:final value)) {
            final index = ordered.indexWhere((profile) => profile.id == value);
            return index >= 0 ? index : null;
          }
          return null;
        },
        itemBuilder: (_, index) {
          final profile = ordered[index];
          return ProfileItem(
            key: ValueKey(profile.id),
            profile: profile,
            groupValue: currentProfileId,
            featured: profile.id == currentProfileId,
            showActions: showActions,
            onChanged: (profileId) {
              ref.read(currentProfileIdProvider.notifier).value = profileId;
            },
          );
        },
      ),
    );
  }
}

class _OutlinedPillButton extends StatelessWidget {
  const _OutlinedPillButton({
    required this.label,
    required this.onPressed,
    this.expand = false,
    this.isLoading = false,
    this.accent = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool expand;
  final bool isLoading;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final tone = LiliGlassTone.of(context);
    final activeColor = accent ? (tone.monochrome ? ink : tone.scheme.primary) : ink;
    return LiliGlassCard(
      borderRadius: BorderRadius.circular(999),
      blur: 14,
      active: accent,
      glow: accent,
      padding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: expand ? 16 : 12,
      ),
      onTap: isLoading ? null : onPressed,
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 10,
        children: [
          if (isLoading) const ActivityIndicator(size: 18),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.callout
                  .of(context, emphasized: true)
                  .copyWith(color: activeColor, letterSpacing: expand ? 2 : 0),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileItem extends ConsumerWidget {
  final Profile profile;
  final int? groupValue;
  final void Function(int? value) onChanged;

  /// The current profile, in the large card with its traffic and actions.
  final bool featured;
  final bool showActions;

  const ProfileItem({
    super.key,
    required this.profile,
    required this.groupValue,
    required this.onChanged,
    this.featured = false,
    this.showActions = true,
  });

  Future<void> _handleDeleteProfile(BuildContext context, WidgetRef ref) async {
    final profilesAction = ref.read(profilesActionProvider.notifier);
    final appLocalizations = context.appLocalizations;
    final users = await profilesAction.providerUsers(profile);
    final res = await dialogs.showMessage(
      title: appLocalizations.tip,
      message: TextSpan(
        text: users.isEmpty
            ? appLocalizations.deleteTip(appLocalizations.profile)
            : appLocalizations.providerInUse(
                profile.realLabel,
                users.map((item) => item.realLabel).join(', '),
              ),
      ),
      destructive: true,
      confirmText: appLocalizations.delete,
    );
    if (res != true) {
      return;
    }
    await profilesAction.deleteProfile(profile.id);
  }

  Future<void> _handlePreview(BuildContext context) async {
    unawaited(
      pushNestedPage<void>(context, PreviewProfileView(profile: profile)),
    );
  }

  SubscriptionInfo? get _subscriptionInfo =>
      profile.type == ProfileType.url ? profile.subscriptionInfo : null;

  String _subtitle(BuildContext context) {
    final info = _subscriptionInfo;
    if (info != null && info.usage != null) {
      final used = info.upload + info.download;
      return '${used.traffic.show} / ${info.total.traffic.show}';
    }
    final appLocalizations = context.appLocalizations;
    return switch (profile.type) {
      ProfileType.url => appLocalizations.remote,
      ProfileType.file => appLocalizations.local,
      ProfileType.custom => appLocalizations.custom,
    };
  }

  Widget _buildTrailing(BuildContext context, {required bool isUpdating}) {
    return AnimatedSwitcher(
      duration: context.motionDuration(commonDuration),
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: AlignmentDirectional.centerEnd,
        children: [...previousChildren, ?currentChild],
      ),
      child: isUpdating
          ? const ActivityIndicator(key: ValueKey('updating'), size: 24)
          : LastUpdateTimeText(
              key: const ValueKey('lastUpdate'),
              lastUpdateDate: profile.lastUpdateDate,
              style: AppTextStyle.footnote.of(context).toLighter,
              compact: true,
            ),
    );
  }

  Future<void> _handleCopyLink(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: profile.url));
    if (context.mounted) {
      dialogs.showBanner(
        context.appLocalizations.copySuccess,
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _handleExportFile(BuildContext context) async {
    final appLocalizations = context.appLocalizations;
    final res = await globalState.safeRun<bool>(() async {
      final mFile = await profile.file;
      final value = await picker.saveFile(
        profile.exportFileName,
        mFile.readAsBytesSync(),
      );
      if (value == null) return false;
      return true;
    }, title: appLocalizations.tip);
    if (res == true && context.mounted) {
      dialogs.showBanner(
        appLocalizations.exportSuccess,
        level: BannerLevel.success,
      );
    }
  }

  void _handlePushGenProfilePage(BuildContext context, int id) {
    BaseNavigator.push(context, ExtendView(profileId: id));
  }

  void _handlePushCustomProfilePage(BuildContext context, int id) {
    BaseNavigator.push(context, CustomProfileView(profileId: id));
  }

  void _handleEdit(BuildContext context) {
    if (profile.type == ProfileType.custom) {
      _handlePushCustomProfilePage(context, profile.id);
    } else {
      unawaited(showEditProfile(context, profile));
    }
  }

  List<PopupMenuItem> _menuItems(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final isUrl = profile.type == ProfileType.url;
    final isCustom = profile.type == ProfileType.custom;
    return [
      PopupMenuItem(
        glyph: AppGlyphs.edit,
        label: appLocalizations.edit,
        onPressed: () => _handleEdit(context),
      ),
      if (isCustom) ...[
        PopupMenuItem(
          glyph: AppGlyphs.textShort,
          label: appLocalizations.rename,
          onPressed: () {
            renameProfile(context, ref, profile);
          },
        ),
        PopupMenuItem(
          glyph: AppGlyphs.eye,
          label: appLocalizations.runtimeConfig,
          onPressed: () {
            _handlePreview(context);
          },
        ),
      ] else
        PopupMenuItem(
          glyph: AppGlyphs.puzzle,
          label: appLocalizations.extend,
          onPressed: () {
            _handlePushGenProfilePage(context, profile.id);
          },
        ),
      if (isUrl)
        PopupMenuItem(
          glyph: AppGlyphs.sync,
          label: appLocalizations.sync,
          onPressed: () => syncProfile(ref, profile),
        ),
      if (!isCustom)
        PopupMenuItem(
          glyph: AppGlyphs.moreCircle,
          label: appLocalizations.more,
          subItems: [
            PopupMenuItem(
              glyph: AppGlyphs.eye,
              label: appLocalizations.runtimeConfig,
              onPressed: () {
                _handlePreview(context);
              },
            ),
            if (isUrl)
              PopupMenuItem(
                glyph: AppGlyphs.copy,
                label: appLocalizations.copyLink,
                onPressed: () {
                  _handleCopyLink(context);
                },
              ),
            if (isUrl)
              PopupMenuItem(
                glyph: AppGlyphs.qrCode,
                label: appLocalizations.qrcode,
                onPressed: () {
                  dialogs.showQrCode(
                    title: profile.realLabel,
                    data: profile.url,
                    message: appLocalizations.shareQrcodeTip,
                  );
                },
              ),
            PopupMenuItem(
              glyph: AppGlyphs.export,
              label: appLocalizations.exportFile,
              onPressed: () {
                _handleExportFile(context);
              },
            ),
          ],
        ),
      PopupMenuItem(
        danger: true,
        glyph: AppGlyphs.delete,
        label: appLocalizations.delete,
        onPressed: () {
          _handleDeleteProfile(context, ref);
        },
      ),
    ];
  }

  String _meta(BuildContext context) {
    final info = _subscriptionInfo;
    final appLocalizations = context.appLocalizations;
    final parts = <String>[];
    final expire = info?.expireDate;
    if (expire != null) {
      final days = expire.difference(DateTime.now()).inDays;
      parts.add(
        appLocalizations.profileExpiresIn(expire.show, days < 0 ? 0 : days),
      );
    }
    if (info != null && info.usage != null) {
      final used = info.upload + info.download;
      parts.add('${used.traffic.show} / ${info.total.traffic.show}');
    }
    if (parts.isEmpty) {
      parts.add(_subtitle(context));
    }
    return parts.join(' · ');
  }

  Widget _buildTraffic(BuildContext context) {
    final info = _subscriptionInfo;
    final usage = info?.usage;
    if (info == null || usage == null) {
      return const SizedBox.shrink();
    }
    final ink = context.colorScheme.onSurface;
    final accent = context.colorScheme.primary;
    final used = info.upload + info.download;
    final appLocalizations = context.appLocalizations;
    final metaStyle = AppTextStyle.footnote
        .of(context)
        .copyWith(color: ink.opacity80);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 12,
            children: [
              Flexible(
                child: Text(
                  '${appLocalizations.usedTraffic} ${used.traffic.show}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: metaStyle,
                ),
              ),
              Flexible(
                child: Text(
                  '${appLocalizations.totalTraffic} ${info.total.traffic.show}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: metaStyle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRSuperellipse(
            borderRadius: AppRadius.full,
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: ink.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: usage,
                    heightFactor: 1,
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          colors: [
                            accent.withValues(alpha: 0.50),
                            accent.withValues(alpha: 0.92),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.35),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: ink.withValues(alpha: 0.14),
                            width: 1,
                          ),
                        ),
                      ),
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

  Widget _buildActions(
    BuildContext context,
    WidgetRef ref, {
    required bool isUpdating,
  }) {
    final appLocalizations = context.appLocalizations;
    final (
      primaryLabel,
      primaryAction,
      primaryLoading,
    ) = switch (profile.type) {
      ProfileType.url => (
        appLocalizations.update,
        () => syncProfile(ref, profile),
        isUpdating,
      ),
      ProfileType.file || ProfileType.custom => (
        appLocalizations.edit,
        () => _handleEdit(context),
        false,
      ),
    };
    final (secondaryLabel, secondaryAction) = switch (profile.type) {
      ProfileType.custom => (
        appLocalizations.runtimeConfig,
        () => _handlePreview(context),
      ),
      ProfileType.url || ProfileType.file => (
        appLocalizations.extend,
        () => _handlePushGenProfilePage(context, profile.id),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: _OutlinedPillButton(
              label: primaryLabel,
              isLoading: primaryLoading,
              accent: true,
              onPressed: primaryAction,
            ),
          ),
          Expanded(
            child: _OutlinedPillButton(
              label: secondaryLabel,
              onPressed: secondaryAction,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUpdating = ref.watch(isUpdatingProvider(profile.updatingKey));
    final isSelected = profile.id == groupValue;
    final ink = context.colorScheme.onSurface;
    final muted = ink.opacity60;
    final tone = LiliGlassTone.of(context);
    final appLocalizations = context.appLocalizations;
    final typeLabel = switch (profile.type) {
      ProfileType.url => appLocalizations.remote,
      ProfileType.file => appLocalizations.local,
      ProfileType.custom => appLocalizations.custom,
    };
    final trailing = profile.type == ProfileType.custom
        ? _GroupsCountChip(profileId: profile.id)
        : _buildTrailing(context, isUpdating: isUpdating);
    final info = _subscriptionInfo;
    final usage = info?.usage;
    final metaStyle = AppTextStyle.footnote
        .of(context)
        .copyWith(color: muted, letterSpacing: 0.8);
    final expire = info?.expireDate;
    final content = featured
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LiliGlowDot(
                          size: 6,
                          color: isSelected ? ink : muted,
                          glow: isSelected && !tone.monochrome,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'CURRENT \u00b7 $typeLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: muted, letterSpacing: 3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing,
                ],
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 16,
                children: [
                  _TrafficRing(
                    fraction: usage,
                    center: usage == null
                        ? '\u2014'
                        : '${(usage * 100).round()}%',
                    label: usage == null
                        ? typeLabel
                        : appLocalizations.usedTraffic,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 5,
                      children: [
                        Text(
                          profile.realLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.custom(
                            context,
                            size: 19,
                            leading: 24,
                            weight: FontWeight.w900,
                          ).copyWith(color: ink),
                        ),
                        if (expire != null)
                          Text(
                            appLocalizations.profileExpiresIn(
                              expire.show,
                              math.max(
                                0,
                                expire.difference(DateTime.now()).inDays,
                              ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
                        if (info != null && info.total > 0)
                          Text(
                            '剩余 ${math.max(0, info.total - info.upload - info.download).traffic.show}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
                        LastUpdateTimeText(
                          lastUpdateDate: profile.lastUpdateDate,
                          style: metaStyle,
                          compact: true,
                        ),
                        _NodeCountLine(style: metaStyle),
                      ],
                    ),
                  ),
                ],
              ),
              _buildTraffic(context),
              if (showActions)
                _buildActions(context, ref, isUpdating: isUpdating),
            ],
          )
        : Row(
            spacing: 13,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: AppShape.full.copyWith(
                    side: BorderSide(
                      color: isSelected
                          ? context.colorScheme.primary.withValues(alpha: 0.65)
                          : ink.withValues(alpha: 0.35),
                      width: 1.3,
                    ),
                  ),
                  color: ink.withValues(alpha: 0.05),
                ),
                child: Text(
                  profile.realLabel.isEmpty
                      ? '\u00b7'
                      : profile.realLabel.characters.first.toUpperCase(),
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 13,
                    leading: 16,
                    weight: FontWeight.w800,
                  ).copyWith(color: ink),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.realLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.custom(
                        context,
                        size: 15,
                        leading: 20,
                        weight: FontWeight.w800,
                      ).copyWith(color: ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _meta(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: muted, letterSpacing: 0.8),
                    ),
                  ],
                ),
              ),
              trailing,
              Text(
                '\u203a',
                style: AppTextStyle.custom(
                  context,
                  size: 18,
                  leading: 22,
                  weight: FontWeight.w300,
                ).copyWith(color: muted),
              ),
            ],
          );
    return ContextMenuRegion(
      menuBuilder: isUpdating ? null : (context) => _menuItems(context, ref),
      child: LiliGlassCard(
        borderRadius: BorderRadius.circular(30),
        blur: 18,
        active: featured || isSelected,
        padding: EdgeInsets.zero,
        child: Card(
          fill: const Color(0x00000000),
          shape: AppShape.all(30),
          enterActionsOnRight: true,
          isSelected: isSelected,
          padding: EdgeInsets.symmetric(
            horizontal: 24,
            vertical: featured ? 26 : 22,
          ),
          onPressed: () {
            onChanged(profile.id);
          },
          child: content,
        ),
      ),
    );
  }
}

class _GroupsCountChip extends ConsumerWidget {
  const _GroupsCountChip({required this.profileId});

  final int profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(profileGroupsCountProvider(profileId)).value;
    if (count == null) {
      return const SizedBox.shrink();
    }
    final ink = context.colorScheme.onSurface;
    return Tooltip(
      message: context.appLocalizations.proxyGroupsCount(count, count.compact),
      child: LiliGlassPill(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          count.compact,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: ink),
        ),
      ),
    );
  }
}

/// Node total of the current profile, from its groups.
class _NodeCountLine extends ConsumerWidget {
  const _NodeCountLine({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      groupsProvider.select((all) {
        final names = <String>{};
        for (final group in all) {
          for (final proxy in group.all) {
            final type = proxy.type.toLowerCase();
            if (GroupTypeExtension.getGroupType(proxy.type) == null &&
                type != 'direct' &&
                type != 'reject') {
              names.add(proxy.name);
            }
          }
        }
        return names.length;
      }),
    );
    if (count == 0) {
      return const SizedBox.shrink();
    }
    return Text(
      '${context.appLocalizations.proxies} $count',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// Traffic ring: progress arc over a faint track, a ticked inner circle,
/// the percentage in large thin numerals at the centre.
class _TrafficRing extends StatelessWidget {
  const _TrafficRing({
    required this.fraction,
    required this.center,
    required this.label,
  });

  final double? fraction;
  final String center;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    final accent = context.colorScheme.primary;
    return SizedBox(
      width: 86,
      height: 86,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: fraction ?? 0),
            duration: commonDuration,
            curve: Curves.easeOutCubic,
            builder: (_, value, _) => CustomPaint(
              size: const Size(86, 86),
              painter: _TrafficRingPainter(
                color: ink,
                accent: accent,
                fraction: value,
              ),
            ),
          ),
          SizedBox(
            width: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  center,
                  maxLines: 1,
                  style: AppTextStyle.custom(
                    context,
                    size: 21,
                    leading: 25,
                    weight: FontWeight.w200,
                  ).copyWith(color: ink),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.custom(
                    context,
                    size: 8,
                    leading: 10,
                    weight: FontWeight.w700,
                  ).copyWith(color: ink.opacity60, letterSpacing: 2),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrafficRingPainter extends CustomPainter {
  const _TrafficRingPainter({
    required this.color,
    required this.accent,
    required this.fraction,
  });

  final Color color;
  final Color accent;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.22),
    );
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: 0.48);
    for (var i = 0; i < 48; i++) {
      final angle = i / 48 * 2 * math.pi;
      final inner = radius - 9;
      final outer = radius - 5;
      canvas.drawLine(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        tickPaint,
      );
    }
    if (fraction > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final sweep = fraction.clamp(0.0, 1.0) * 2 * math.pi;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = accent.withValues(alpha: 0.2),
      );
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = accent,
      );
    }
  }

  @override
  bool shouldRepaint(_TrafficRingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.fraction != fraction;
}

class ReorderableProfilesSheet extends ConsumerStatefulWidget {
  final List<Profile> profiles;

  const ReorderableProfilesSheet({super.key, required this.profiles});

  @override
  ConsumerState<ReorderableProfilesSheet> createState() =>
      _ReorderableProfilesSheetState();
}

class _ReorderableProfilesSheetState
    extends ConsumerState<ReorderableProfilesSheet> {
  late List<Profile> profiles;

  @override
  void initState() {
    super.initState();
    profiles = List.from(widget.profiles);
  }

  Widget _buildItem(int index) {
    final position = ItemPosition.get(index, profiles.length);
    final profile = profiles[index];
    return ReorderDragStartListener(
      key: Key(profile.id.toString()),
      index: index,
      child: ItemPositionProvider(
        position: position,
        child: DecorationListItem(
          contentPadding: EdgeInsetsDirectional.only(
            start: context.listInsets.leading,
          ),
          trailing: SortHandle(index: index),
          title: Text(profile.realLabel),
        ),
      ),
    );
  }

  void _handleSave() {
    Navigator.of(context).pop();
    final latest = ref.read(profilesProvider);
    final ids = {for (final profile in profiles) profile.id};
    ref.read(profilesProvider.notifier).reorder([
      for (final profile in profiles) ?latest.getProfile(profile.id),
      for (final profile in latest)
        if (!ids.contains(profile.id)) profile,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return Scaffold(
      confirmationAction: IconButtonData(
        glyph: AppGlyphs.check,
        onPressed: _handleSave,
        tooltip: context.appLocalizations.save,
      ),
      body: PrismReorderableListView(
        padding: context.listInsets.page(
          top: context.contentTopPadding,
          bottom: 32 + context.bottomInset,
        ),
        proxyDecorator: (child, index, animation) {
          return commonProxyDecorator(_buildItem(index), index, animation);
        },
        onReorderItem: (oldIndex, newIndex) {
          setState(() {
            profiles = profiles.copyAndReorder(oldIndex, newIndex);
          });
        },
        itemBuilder: (_, index) {
          return _buildItem(index);
        },
        itemCount: profiles.length,
      ),
      title: appLocalizations.profilesSort,
    );
  }
}
