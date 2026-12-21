import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme_color.dart';

/// 狸哩主题试色卡：把首页缩成一张小卡——柔光环境底、刻度环里的狸哩、
/// 玻璃状态胶囊、三块磨砂卡面样片和一条速度细线，切明暗、底色、狸色或
/// 色彩风格时立刻跟着变。
class LiliThemeSpecimen extends ConsumerWidget {
  const LiliThemeSpecimen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final brightness = ref.watch(currentBrightnessProvider);
    final scheme = ref.watch(genColorSchemeProvider(brightness));
    final themeSetting = ref.watch(themeSettingProvider);
    final primaryColor = themeSetting.primaryColor;
    final accentName = primaryColor == null
        ? l.liliSystemAccent
        : LiliAccent.match(primaryColor)?.label ?? Color(primaryColor).hex;
    final modeName = switch (themeSetting.themeMode) {
      ThemeMode.system => l.auto,
      ThemeMode.light => l.light,
      ThemeMode.dark => l.dark,
    };
    final level = context.raisedSurfaceLevel;
    final page = SurfaceLevel.page.colorOf(scheme);
    final card = SurfaceLevel.card.colorOf(scheme);
    final block = SurfaceLevel.block.colorOf(scheme);
    final inset = SurfaceLevel.inset.colorOf(scheme);
    final ink = scheme.onSurface;
    final muted = ink.withValues(alpha: 0.55);
    final outline = scheme.outlineVariant;
    final dark = brightness == Brightness.dark;
    final monochrome = isLiliMonochromeColor(scheme.primary);
    final pureBlack = dark && scheme.surface.toARGB32() == 0xFF000000;
    final accent = scheme.primary;
    final orbScale = pureBlack ? 0.0 : (monochrome ? 0.35 : 1.0);
    final lift = pureBlack ? 0.0 : 1.0;
    final pageTop = Color.alphaBlend(
      accent.withValues(alpha: (dark ? 0.10 : 0.05) * lift),
      page,
    );
    final pageBottom = Color.alphaBlend(
      scheme.secondary.withValues(alpha: (dark ? 0.08 : 0.04) * lift),
      page,
    );
    final hairline = dark
        ? Colors.white.withValues(alpha: 0.14)
        : ink.withValues(alpha: 0.08);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.listInsets.margin),
      child: Container(
        padding: EdgeInsets.all(context.listInsets.leading),
        decoration: ShapeDecoration(
          color: level.colorOf(context.colorScheme),
          shape: AppShape.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'LILI CLASH',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                    color: muted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${l.preview} · $accentName · $modeName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppCorner.xl),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [pageTop, page, pageBottom],
                          stops: const [0, 0.55, 1],
                        ),
                      ),
                    ),
                  ),
                  if (orbScale > 0) ...[
                    Positioned(
                      top: -74,
                      right: -62,
                      child: IgnorePointer(
                        child: _SpecimenOrb(
                          size: 190,
                          color: accent.withValues(
                            alpha: (dark ? 0.34 : 0.22) * orbScale,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -82,
                      left: -62,
                      child: IgnorePointer(
                        child: _SpecimenOrb(
                          size: 190,
                          color: scheme.secondary.withValues(
                            alpha: (dark ? 0.26 : 0.16) * orbScale,
                          ),
                        ),
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppCorner.xl),
                      border: Border.all(color: hairline, width: 1),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: dark ? 0.06 : 0.35),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.4],
                      ),
                    ),
                    child: Column(
                      children: [
                        LiliHalo(
                          size: 152,
                          intensity: 1.15,
                          child: SizedBox.square(
                            dimension: 132,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size.square(132),
                                  painter: _SpecimenRingPainter(
                                    ink: ink,
                                    accent: accent,
                                  ),
                                ),
                                Container(
                                  width: 86,
                                  height: 86,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Colors.white.withValues(
                                          alpha: dark ? 0.18 : 0.72,
                                        ),
                                        Colors.white.withValues(
                                          alpha: dark ? 0.05 : 0.30,
                                        ),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: hairline,
                                      width: 1,
                                    ),
                                    boxShadow: monochrome || pureBlack
                                        ? null
                                        : [
                                            BoxShadow(
                                              color: accent.withValues(
                                                alpha: dark ? 0.30 : 0.18,
                                              ),
                                              blurRadius: 18,
                                            ),
                                          ],
                                  ),
                                  alignment: Alignment.center,
                                  child: Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: ink, width: 2),
                                    ),
                                    child: ClipOval(
                                      child: Image.asset(
                                        'assets/images/avatar/lili-normal.webp',
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        LiliGlassPill(
                          accent: accent,
                          active: true,
                          glow: !monochrome,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LiliGlowDot(
                                size: 6,
                                color: accent,
                                glow: !monochrome && !pureBlack,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '现在：狸哩在陪你',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: monochrome ? ink : accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _SpecimenTile(
                                color: card,
                                ink: ink,
                                outline: outline,
                                dark: dark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SpecimenTile(
                                color: block,
                                ink: ink,
                                outline: outline,
                                dark: dark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SpecimenTile(
                                color: inset,
                                ink: ink,
                                outline: outline,
                                dark: dark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 22,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    accent.withValues(alpha: 0.92),
                                    accent.withValues(alpha: 0.68),
                                  ],
                                ),
                                boxShadow: monochrome || pureBlack
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.38),
                                          blurRadius: 12,
                                        ),
                                      ],
                              ),
                              child: Center(
                                child: GlyphIcon(
                                  AppGlyphs.power,
                                  size: 12,
                                  color: scheme.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color.alphaBlend(
                                  accent.withValues(alpha: 0.16),
                                  scheme.primaryContainer,
                                ),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.35),
                                  width: 1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 18,
                                child: CustomPaint(
                                  painter: _SpecimenSparkPainter(accent),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

class _SpecimenOrb extends StatelessWidget {
  const _SpecimenOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: 0),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.58, 1],
          ),
        ),
      ),
    );
  }
}

class _SpecimenTile extends StatelessWidget {
  const _SpecimenTile({
    required this.color,
    required this.ink,
    required this.outline,
    required this.dark,
  });

  final Color color;
  final Color ink;
  final Color outline;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppCorner.md),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: dark ? 0.78 : 0.70),
            color.withValues(alpha: dark ? 0.52 : 0.42),
          ],
        ),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.14)
              : outline.withValues(alpha: 0.75),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.22 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SpecimenBar(width: 32, height: 5, color: ink.withValues(alpha: 0.75)),
          const SizedBox(height: 6),
          _SpecimenBar(width: 20, height: 4, color: ink.withValues(alpha: 0.35)),
        ],
      ),
    );
  }
}

class _SpecimenBar extends StatelessWidget {
  const _SpecimenBar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(color: color, shape: AppShape.full),
    );
  }
}

/// 首页的刻度环：外圈刻度、虚线圈和一段走色弧。
class _SpecimenRingPainter extends CustomPainter {
  const _SpecimenRingPainter({required this.ink, required this.accent});

  final Color ink;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 2;
    final tick = Paint()
      ..color = ink.withValues(alpha: 0.7)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30;
      final long = i % 5 == 0;
      final r1 = outer - (long ? 8 : 5);
      canvas.drawLine(
        center + Offset(math.cos(angle) * r1, math.sin(angle) * r1),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        tick,
      );
    }
    final dash = Paint()
      ..color = ink.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 48; i += 2) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 45),
        i * math.pi / 24,
        math.pi / 24,
        false,
        dash,
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 51),
      -math.pi / 2,
      math.pi * 0.72,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SpecimenRingPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.accent != accent;
}

class _SpecimenSparkPainter extends CustomPainter {
  const _SpecimenSparkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      final y = size.height * (0.55 + 0.32 * math.sin(i * 0.9));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SpecimenSparkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 明暗：跟随系统 / 白 / 黑，滑动指示条就是底栏和「我的」里用的那一种。
class LiliLightDarkPicker extends ConsumerWidget {
  const LiliLightDarkPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final themeMode = ref.watch(
      themeSettingProvider.select((state) => state.themeMode),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoHeader(info: Info(label: l.liliLightDark, glyph: AppGlyphs.sun)),
        Padding(
          padding: context.listInsets.page(
            top: infoSectionContentGap + segmentedControlOverhangY,
            bottom: segmentedControlOverhangY,
          ),
          child: SegmentedControl<ThemeMode>(
            segments: [
              (ThemeMode.system, l.auto),
              (ThemeMode.light, l.light),
              (ThemeMode.dark, l.dark),
            ],
            value: themeMode,
            onChanged: (value) => ref
                .read(themeSettingProvider.notifier)
                .update((state) => state.copyWith(themeMode: value)),
          ),
        ),
      ],
    );
  }
}

/// 夜间底色：深空（卡片一层层浮起）或纯黑（OLED 屏收成 #000）。
class LiliDarkCanvasPicker extends ConsumerWidget {
  const LiliDarkCanvasPicker({super.key});

  void _select(WidgetRef ref, bool value) {
    ref
        .read(themeSettingProvider.notifier)
        .update((state) => state.copyWith(pureBlack: value));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final pureBlack = ref.watch(
      themeSettingProvider.select((state) => state.pureBlack),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoHeader(
          info: Info(label: l.liliDarkCanvas, glyph: AppGlyphs.pureBlack),
        ),
        Padding(
          padding: context.listInsets.page(top: infoSectionContentGap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CanvasTile(
                  value: false,
                  label: l.liliCanvasDeep,
                  selected: !pureBlack,
                  onPressed: () => _select(ref, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CanvasTile(
                  value: true,
                  label: l.pureBlack,
                  selected: pureBlack,
                  onPressed: () => _select(ref, true),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CanvasTile extends ConsumerWidget {
  const _CanvasTile({
    required this.value,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final bool value;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = ref.watch(
      genColorSchemeProvider(Brightness.dark, pureBlack: value),
    );
    final colorScheme = context.colorScheme;
    final level = context.raisedSurfaceLevel;
    final page = SurfaceLevel.page.colorOf(scheme);
    final card = SurfaceLevel.card.colorOf(scheme);
    final ink = scheme.onSurface;
    return PressSurface(
      fill: level.colorOf(colorScheme),
      shape: AppShape.lg,
      side: BorderSide(
        color: selected ? colorScheme.onSurface : colorScheme.outlineVariant,
        width: selected ? 2 : 1,
      ),
      ringStandsOff: true,
      selected: selected,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 66,
              padding: const EdgeInsets.all(10),
              decoration: ShapeDecoration(
                color: page,
                shape: AppShape.md.copyWith(
                  side: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: ShapeDecoration(
                      color: card,
                      shape: AppShape.sm.copyWith(
                        side: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SpecimenBar(
                          width: 32,
                          height: 5,
                          color: ink.withValues(alpha: 0.8),
                        ),
                        const SizedBox(height: 6),
                        _SpecimenBar(
                          width: 20,
                          height: 4,
                          color: ink.withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 6),
                        _SpecimenBar(
                          width: 26,
                          height: 4,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: selected)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 4),
                  GlyphIcon(
                    AppGlyphs.check,
                    size: 16,
                    color: colorScheme.onSurface,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 底栏：悬浮胶囊或固定在屏幕底边，小图直接画出条子落的位置。
class LiliBottomBarPicker extends ConsumerWidget {
  const LiliBottomBarPicker({super.key});

  void _select(WidgetRef ref, bool floating) {
    ref
        .read(appSettingProvider.notifier)
        .update((state) => state.copyWith(floatingNavigationBar: floating));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final floating = ref.watch(themeFloatingBarProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoHeader(
          info: Info(label: l.navigationBarStyle, glyph: AppGlyphs.layers),
        ),
        Padding(
          padding: context.listInsets.page(top: infoSectionContentGap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _BarStyleTile(
                  floating: true,
                  label: l.floating,
                  selected: floating,
                  onPressed: () => _select(ref, true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BarStyleTile(
                  floating: false,
                  label: l.docked,
                  selected: !floating,
                  onPressed: () => _select(ref, false),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarStyleTile extends StatelessWidget {
  const _BarStyleTile({
    required this.floating,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final bool floating;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final level = context.raisedSurfaceLevel;
    final page = SurfaceLevel.page.colorOf(colorScheme);
    final dock = SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme);
    final ink = colorScheme.onSurface;
    final dark = colorScheme.brightness == Brightness.dark;
    final mono = isLiliMonochromeColor(colorScheme.primary);
    final bar = Container(
      height: 16,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
              dock,
            ),
            Color.alphaBlend(
              colorScheme.primary.withValues(
                alpha: mono ? 0 : (dark ? 0.10 : 0.05),
              ),
              dock,
            ),
          ],
        ),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.16)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < 4; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == 0 ? colorScheme.primary : ink.withValues(alpha: 0.28),
                boxShadow: i == 0 && !mono
                    ? [
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.5),
                          blurRadius: 5,
                        ),
                      ]
                    : null,
              ),
              child: const SizedBox.square(dimension: 4),
            ),
        ],
      ),
    );
    return PressSurface(
      fill: level.colorOf(colorScheme),
      shape: AppShape.lg,
      side: BorderSide(
        color: selected ? colorScheme.onSurface : colorScheme.outlineVariant,
        width: selected ? 2 : 1,
      ),
      ringStandsOff: true,
      selected: selected,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRSuperellipse(
              borderRadius: AppRadius.md,
              child: Container(
                height: 66,
                color: page,
                child: Stack(
                  children: [
                    Positioned(
                      left: 10,
                      top: 10,
                      child: _SpecimenBar(
                        width: 26,
                        height: 5,
                        color: ink.withValues(alpha: 0.6),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 22,
                      child: _SpecimenBar(
                        width: 44,
                        height: 4,
                        color: ink.withValues(alpha: 0.2),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 32,
                      child: _SpecimenBar(
                        width: 36,
                        height: 4,
                        color: ink.withValues(alpha: 0.2),
                      ),
                    ),
                    if (floating)
                      Positioned(left: 10, right: 10, bottom: 8, child: bar)
                    else
                      Positioned(left: 8, right: 8, bottom: 0, child: bar),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: selected)
                        .copyWith(color: ink),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 4),
                  GlyphIcon(AppGlyphs.check, size: 16, color: ink),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
