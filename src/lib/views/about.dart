import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// 狸哩clash 关于页：只展示本软件自身信息，不放上游项目/社群外链，
/// 也不提供上游更新入口（定制版更新走新安装包覆盖安装）。
class AboutView extends ConsumerWidget {
  const AboutView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    return Scaffold(
      title: appLocalizations.about,
      body: ListView(
        padding: context.listInsets.page().copyWith(
          top: context.contentTopPadding,
          bottom: 32 + context.bottomInset,
        ),
        children: [
          _AboutHero(
            onEnterDeveloperMode: () {
              ref
                  .read(appSettingProvider.notifier)
                  .update((state) => state.copyWith(developerMode: true));
              dialogs.showBanner(
                appLocalizations.developerModeEnableTip,
                level: BannerLevel.success,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AboutHero extends StatelessWidget {
  final VoidCallback onEnterDeveloperMode;

  const _AboutHero({required this.onEnterDeveloperMode});

  static const _logoSize = 96.0;
  static const _logoInset = 14.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final appLocalizations = context.appLocalizations;
    return Padding(
      padding: context.listInsets.page(top: infoSectionSpacing),
      child: Column(
        children: [
          _DeveloperModeDetector(
            onEnterDeveloperMode: onEnterDeveloperMode,
            child: SizedBox.square(
              dimension: _logoSize + 20,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TickRingPainter(colorScheme.onSurface),
                    ),
                  ),
                  Center(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: AppShape.all(AppCorner.fit(_logoSize)).copyWith(
                          side: BorderSide(
                            color: colorScheme.onSurface,
                            width: 1.3,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(_logoInset),
                        child: Image.asset(
                          'assets/images/icon.png',
                          width: _logoSize - _logoInset * 2,
                          height: _logoSize - _logoInset * 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            displayAppName,
            style: AppTextStyle.title2.of(context, emphasized: true),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _Pill(
                label: installedVersionLabel(globalState.packageInfo.version),
                emphasized: true,
              ),
              const _Pill(label: 'GPL-3.0'),
            ],
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              appLocalizations.desc,
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.65),
                    height: 1.5,
                  ),
            ),
          ),
          const SizedBox(height: 28),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: const _AuthorRow(),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: const _CheckUpdateRow(),
          ),
        ],
      ),
    );
  }
}

class _AuthorRow extends StatelessWidget {
  const _AuthorRow();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final line = Container(
      height: 1,
      color: colorScheme.onSurface.withValues(alpha: 0.16),
    );
    return Column(
      children: [
        line,
        Semantics(
          button: true,
          label: '作者 X：@Love_Tifa_01',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(
              launchUrl(
                Uri.parse('https://x.com/Love_Tifa_01'),
                mode: LaunchMode.externalApplication,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '作者 X：@Love_Tifa_01',
                      style: AppTextStyle.callout
                          .of(context)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '›',
                    style: AppTextStyle.title3
                        .of(context)
                        .copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

class _TickRingPainter extends CustomPainter {
  const _TickRingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.width / 2 - 0.65;
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = color,
    );
    final tick = Paint()
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: 0.75);
    const count = 72;
    for (var i = 0; i < count; i++) {
      final angle = i / count * math.pi * 2;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * (outer - 7),
        center + dir * (outer - 2.5),
        tick,
      );
    }
  }

  @override
  bool shouldRepaint(_TickRingPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _Pill extends StatelessWidget {
  final String label;
  final bool emphasized;

  const _Pill({required this.label, this.emphasized = false});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: AppShape.full.copyWith(
          side: BorderSide(
            color: colorScheme.onSurface,
            width: emphasized ? 1.6 : 1.2,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label,
          style: AppTextStyle.caption1
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.onSurface),
        ),
      ),
    );
  }
}

class _DeveloperModeDetector extends StatefulWidget {
  final Widget child;
  final VoidCallback onEnterDeveloperMode;

  const _DeveloperModeDetector({
    required this.child,
    required this.onEnterDeveloperMode,
  });

  @override
  State<_DeveloperModeDetector> createState() => _DeveloperModeDetectorState();
}

class _DeveloperModeDetectorState extends State<_DeveloperModeDetector> {
  int _counter = 0;
  Timer? _timer;

  void _handleTap() {
    _counter++;
    if (_counter >= 5) {
      widget.onEnterDeveloperMode();
      _resetCounter();
    } else {
      _timer?.cancel();
      _timer = Timer(const Duration(seconds: 1), _resetCounter);
    }
  }

  void _resetCounter() {
    _counter = 0;
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(onTap: _handleTap, child: widget.child);
  }
}


class _CheckUpdateRow extends StatelessWidget {
  const _CheckUpdateRow();

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final line = Container(
      height: 1,
      color: colorScheme.onSurface.withValues(alpha: 0.16),
    );
    return Column(
      children: [
        Semantics(
          button: true,
          label: '检查更新',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(checkLiliUpdate(manual: true)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '检查更新',
                      style: AppTextStyle.callout
                          .of(context)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '›',
                    style: AppTextStyle.title3
                        .of(context)
                        .copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
        line,
      ],
    );
  }
}
