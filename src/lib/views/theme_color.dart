import 'dart:async';
import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeFloatingBarProvider = appSettingProvider.select(
  (state) => state.floatingNavigationBar,
);

final themeLiquidGlassProvider = themeSettingProvider.select(
  (state) => state.liquidGlass != LiquidGlassMode.none,
);

class ThemeResetButton extends StatelessWidget {
  const ThemeResetButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TonalButtonTheme(
      size: TonalButtonSize.section,
      child: ElasticPress(
        child: IconButton(
          tooltip: context.appLocalizations.reset,
          onPressed: onPressed,
          icon: const GlyphIcon(AppGlyphs.reset),
        ),
      ),
    );
  }
}

/// 狸色：狸哩clash 自己的配色盘。墨白（纯黑 / 纯白）打头，后面是取自狸哩
/// 头像的九种颜色；另有一颗跟随系统的取色、用户自定义的颜色，以及入口
/// 打开取色盘。
class LiliAccentPicker extends ConsumerWidget {
  const LiliAccentPicker({super.key});

  Future<void> _handleReset(BuildContext context, WidgetRef ref) async {
    final l = context.appLocalizations;
    final res = await dialogs.showMessage(
      message: TextSpan(text: l.resetTip),
      destructive: true,
      confirmText: l.reset,
    );
    if (res != true || !context.mounted) {
      return;
    }
    ref.read(themeSettingProvider.notifier).update(
      (state) => state.copyWith(
        primaryColors: defaultPrimaryColors,
        primaryColor: defaultPrimaryColor,
      ),
    );
  }

  Future<void> _handleDelete(
    BuildContext context,
    WidgetRef ref,
    int color,
  ) async {
    final l = context.appLocalizations;
    final res = await dialogs.showMessage(
      message: TextSpan(text: l.deleteTip(l.color)),
      destructive: true,
      confirmText: l.delete,
    );
    if (res != true || !context.mounted) {
      return;
    }
    ref.read(themeSettingProvider.notifier).update((state) {
      final primaryColors = List<int>.from(state.primaryColors)..remove(color);
      var primaryColor = state.primaryColor;
      if (primaryColor == color) {
        primaryColor = primaryColors.contains(defaultPrimaryColor)
            ? defaultPrimaryColor
            : null;
      }
      return state.copyWith(
        primaryColors: primaryColors,
        primaryColor: primaryColor,
      );
    });
  }

  void _showColorSheet(
    BuildContext context,
    Color initialColor,
    ValueChanged<int> onConfirmed,
  ) {
    showNestedSheet<void>(
      context,
      detents: const [0.9],
      builder: (_) => LiliCustomColorSheet(
        initialColor: initialColor,
        onConfirmed: (color) {
          if (context.mounted) {
            onConfirmed(color);
          }
        },
      ),
    );
  }

  void _handleAdd(BuildContext context, WidgetRef ref) {
    final primaryColor = ref.read(themeSettingProvider).primaryColor;
    _showColorSheet(
      context,
      primaryColor != null
          ? Color(primaryColor)
          : ref.read(dynamicColorProvider).accentColor,
      (color) => _update(
        ref,
        (state) => state.copyWith(
          primaryColors: state.primaryColors.contains(color)
              ? state.primaryColors
              : [...state.primaryColors, color],
          primaryColor: color,
        ),
      ),
    );
  }

  void _handleEdit(BuildContext context, WidgetRef ref, int color) {
    _showColorSheet(
      context,
      Color(color),
      (edited) => _update(ref, (state) {
        final index = state.primaryColors.indexOf(color);
        if (edited == color || index == -1) {
          return state;
        }
        final primaryColors = List<int>.from(state.primaryColors);
        if (primaryColors.contains(edited)) {
          primaryColors.removeAt(index);
        } else {
          primaryColors[index] = edited;
        }
        return state.copyWith(
          primaryColors: primaryColors,
          primaryColor: state.primaryColor == color
              ? edited
              : state.primaryColor,
        );
      }),
    );
  }

  void _update(WidgetRef ref, ThemeProps Function(ThemeProps state) update) {
    ref.read(themeSettingProvider.notifier).update(update);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final themeColors = ref.watch(
      themeSettingProvider.select(
        (state) => ThemeColorsSelectorState(
          primaryColor: state.primaryColor,
          primaryColors: state.primaryColors,
          colorStyle: state.colorStyle,
          isDefault:
              state.primaryColor == defaultPrimaryColor &&
              intListEquality.equals(state.primaryColors, defaultPrimaryColors),
        ),
      ),
    );
    final brightness = ref.watch(currentBrightnessProvider);
    final systemColor = ref.watch(dynamicColorProvider).seedOf(brightness);
    final colorScheme = context.colorScheme;
    final level = context.raisedSurfaceLevel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoHeader(
          info: Info(label: l.liliTint, glyph: AppGlyphs.palette),
          actions: [
            if (!themeColors.isDefault)
              ThemeResetButton(onPressed: () => _handleReset(context, ref)),
          ],
        ),
        Padding(
          padding: context.listInsets.page(top: infoSectionContentGap),
          child: Container(
            padding: EdgeInsets.all(context.listInsets.leading),
            decoration: ShapeDecoration(
              color: level.colorOf(colorScheme),
              shape: AppShape.xl,
            ),
            child: SurfaceScope(
              level: level,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _AccentTile(
                    color: null,
                    label: l.liliSystemAccent,
                    fill: systemColor,
                    isInk: false,
                    selected: themeColors.primaryColor == null,
                    onPressed: () => _update(
                      ref,
                      (state) => state.copyWith(primaryColor: null),
                    ),
                  ),
                  for (final color in themeColors.primaryColors)
                    _AccentTile(
                      color: color,
                      label:
                          LiliAccent.match(color)?.label ?? Color(color).hex,
                      fill: Color(color),
                      isInk: color == defaultPrimaryColor,
                      selected: themeColors.primaryColor == color,
                      onPressed: () => _update(
                        ref,
                        (state) => state.copyWith(primaryColor: color),
                      ),
                      menuItems: [
                        PopupMenuItem(
                          glyph: AppGlyphs.edit,
                          label: l.edit,
                          onPressed: () => _handleEdit(context, ref, color),
                        ),
                        PopupMenuItem(
                          danger: true,
                          glyph: AppGlyphs.delete,
                          label: l.delete,
                          onPressed: () => _handleDelete(context, ref, color),
                        ),
                      ],
                    ),
                  _AddAccentTile(onPressed: () => _handleAdd(context, ref)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AccentTile extends StatelessWidget {
  const _AccentTile({
    required this.color,
    required this.label,
    required this.fill,
    required this.isInk,
    required this.selected,
    required this.onPressed,
    this.menuItems,
  });

  /// null 表示跟随系统的取色。
  final int? color;
  final String label;
  final Color fill;
  final bool isInk;
  final bool selected;
  final VoidCallback onPressed;
  final List<PopupMenuItem>? menuItems;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final surface = PressSurface(
      fill: selected ? fill.withValues(alpha: 0.14) : const Color(0x00000000),
      shape: AppShape.full,
      side: BorderSide(
        color: selected ? colorScheme.onSurface : colorScheme.outlineVariant,
        width: selected ? 2 : 1,
      ),
      ringStandsOff: true,
      selected: selected,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AccentDot(color: color, fill: fill, isInk: isInk),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context, emphasized: selected)
                    .copyWith(color: colorScheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
    final menuItems = this.menuItems;
    return Semantics(
      button: true,
      selected: selected,
      label: color == null ? l.liliSystemAccent : Color(color!).hex,
      child: menuItems == null
          ? surface
          : ContextMenuRegion(menuItems: menuItems, child: surface),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.color,
    required this.fill,
    required this.isInk,
  });

  static const double size = 22;

  final int? color;
  final Color fill;
  final bool isInk;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isInk ? null : fill,
        gradient: isInk
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF000000), Color(0xFF000000), Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
                stops: [0, 0.46, 0.54, 1],
              )
            : null,
        border: Border.all(color: colorScheme.outlineVariant),
      ),
    );
    if (color != null) {
      return dot;
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          dot,
          const Positioned(right: -4, bottom: -4, child: _EyedropperBadge(size: 15)),
        ],
      ),
    );
  }
}

class _EyedropperBadge extends StatelessWidget {
  const _EyedropperBadge({required this.size});

  static const double _gap = 1.5;

  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(_gap),
      decoration: ShapeDecoration(
        color: context.surfaceLevel.colorOf(colorScheme),
        shape: AppShape.circle,
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: context.raisedSurfaceLevel.colorOf(colorScheme),
          shape: AppShape.circle,
        ),
        child: Center(
          child: GlyphIcon(
            AppGlyphs.eyedropper,
            size: size - _gap * 2 - 4,
            color: colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _AddAccentTile extends StatelessWidget {
  const _AddAccentTile({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colorScheme = context.colorScheme;
    return Tooltip(
      message: l.add,
      child: PressSurface(
        fill: const Color(0x00000000),
        shape: AppShape.full,
        side: BorderSide(color: colorScheme.outlineVariant),
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlyphIcon(
                AppGlyphs.add,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                l.customColor,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 色彩风格：鲜明 / 柔和 / 氛围 / 单色。每块用一个示例种子（选墨白时借
/// 狸紫来示意）画出三种主色，选哪个，整套界面的取色就跟着换哪种。
class LiliTonePicker extends ConsumerWidget {
  const LiliTonePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final colorStyle = ref.watch(
      themeSettingProvider.select((state) => state.colorStyle),
    );
    final primaryColor = ref.watch(
      themeSettingProvider.select((state) => state.primaryColor),
    );
    final brightness = ref.watch(currentBrightnessProvider);
    final dynamicSeed = ref.watch(dynamicColorProvider).seedOf(brightness);
    final rawSeed = primaryColor == null ? dynamicSeed : Color(primaryColor);
    final seed = isLiliMonochromeColor(rawSeed)
        ? const Color(liliLilacColor)
        : rawSeed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoHeader(info: Info(label: l.liliTone, glyph: AppGlyphs.paintbrush)),
        Padding(
          padding: context.listInsets.page(top: infoSectionContentGap),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = max(0.0, (constraints.maxWidth - 10) / 2);
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final style in ColorStyle.values)
                    SizedBox(
                      width: width,
                      child: _ToneTile(
                        style: style,
                        seed: seed,
                        brightness: brightness,
                        selected: style == colorStyle,
                        onPressed: () => ref
                            .read(themeSettingProvider.notifier)
                            .update((state) => state.copyWith(colorStyle: style)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ToneTile extends StatelessWidget {
  const _ToneTile({
    required this.style,
    required this.seed,
    required this.brightness,
    required this.selected,
    required this.onPressed,
  });

  static final _schemes = <(Color, Brightness, ColorStyle), ColorScheme>{};

  static ColorScheme _schemeOf(
    Color seed,
    Brightness brightness,
    ColorStyle style,
  ) {
    final key = (seed, brightness, style);
    final cached = _schemes[key];
    if (cached != null) {
      return cached;
    }
    if (_schemes.length > 32) {
      _schemes.remove(_schemes.keys.first);
    }
    final scheme = seededColorScheme(
      seedColor: seed,
      brightness: brightness,
      style: style,
    );
    return _schemes[key] = scheme;
  }

  final ColorStyle style;
  final Color seed;
  final Brightness brightness;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final level = context.raisedSurfaceLevel;
    final scheme = _schemeOf(seed, brightness, style);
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
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ToneDot(color: scheme.primary),
                const SizedBox(width: 5),
                _ToneDot(color: scheme.secondary),
                const SizedBox(width: 5),
                _ToneDot(color: scheme.tertiary),
                const Spacer(),
                if (selected)
                  GlyphIcon(
                    AppGlyphs.check,
                    size: 16,
                    color: colorScheme.onSurface,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              style.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: selected)
                  .copyWith(color: colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToneDot extends StatelessWidget {
  const _ToneDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: ShapeDecoration(color: color, shape: AppShape.circle),
    );
  }
}

/// 自定义颜色的取色页：上面是这颗颜色在浅色 / 深色下的样子，下面填六位
/// 十六进制或直接从色盘里挑。
class LiliCustomColorSheet extends StatefulWidget {
  const LiliCustomColorSheet({
    super.key,
    required this.initialColor,
    required this.onConfirmed,
  });

  final Color initialColor;

  /// Runs once the sheet has closed, so retheming every page cannot stall it.
  final ValueChanged<int> onConfirmed;

  @override
  State<LiliCustomColorSheet> createState() => _LiliCustomColorSheetState();
}

class _LiliCustomColorSheetState extends State<LiliCustomColorSheet> {
  late final _controller = ValueNotifier<Color>(widget.initialColor);

  void _confirm() {
    final color = _controller.value.toARGB32();
    final onConfirmed = widget.onConfirmed;
    unawaited(
      ModalRoute.of(context)!.completed.whenComplete(() => onConfirmed(color)),
    );
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    // Clears Android's edge back-swipe zone; exclusion rects stop at 200 dp.
    final gestureInsets = MediaQuery.systemGestureInsetsOf(context);
    return Scaffold(
      title: l.customColor,
      confirmationAction: IconButtonData(
        glyph: AppGlyphs.check,
        tooltip: l.confirm,
        onPressed: _confirm,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          max(context.listInsets.margin, gestureInsets.left),
          context.contentTopPadding,
          max(context.listInsets.margin, gestureInsets.right),
          20 + context.bottomInset,
        ),
        children: [
          ValueListenableBuilder<Color>(
            valueListenable: _controller,
            builder: (_, color, _) => _LiliColorPreview(
              color: color,
              onChanged: (value) => _controller.value = value,
            ),
          ),
          const SizedBox(height: infoSectionSpacing),
          Palette(controller: _controller),
        ],
      ),
    );
  }
}

class _LiliColorPreview extends ConsumerWidget {
  const _LiliColorPreview({required this.color, required this.onChanged});

  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final level = context.raisedSurfaceLevel;
    final colorScheme = context.colorScheme;
    Widget chip(Brightness brightness) {
      final scheme = ref.watch(
        genColorSchemeProvider(brightness, color: color),
      );
      final page = SurfaceLevel.page.colorOf(scheme);
      final ink = scheme.onSurface;
      return Expanded(
        child: Semantics(
          label: brightness == Brightness.light ? l.light : l.dark,
          child: Container(
            height: 84,
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(
              color: page,
              shape: AppShape.md.copyWith(
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: ShapeDecoration(
                    color: scheme.primary,
                    shape: AppShape.circle,
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: 0.62,
                  child: Container(
                    height: 5,
                    decoration: ShapeDecoration(
                      color: ink.withValues(alpha: 0.75),
                      shape: AppShape.full,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(context.listInsets.leading),
      decoration: ShapeDecoration(
        color: level.colorOf(colorScheme),
        shape: AppShape.xl,
      ),
      child: SurfaceScope(
        level: level,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 10,
              children: [chip(Brightness.light), chip(Brightness.dark)],
            ),
            const SizedBox(height: 12),
            HexColorField(color: color, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
