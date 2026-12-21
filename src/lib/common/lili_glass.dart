import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lili_theme.dart';

/// 磨砂玻璃（frosted glass）视觉基调的公共判定：亮/暗、墨白、纯黑。
///
/// 全部从当前 [ColorScheme] 推断，不依赖具体页面状态：
/// - 墨白主题里 primary 是纯黑 / 纯白，靠 [isLiliMonochromeColor] 判断；
/// - 纯黑（OLED）主题里 surface 收成 #000，据此压低背景光晕。
class LiliGlassTone {
  const LiliGlassTone({
    required this.scheme,
    required this.dark,
    required this.monochrome,
    required this.pureBlack,
  });

  factory LiliGlassTone.of(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final monochrome = isLiliMonochromeColor(scheme.primary);
    final pureBlack = dark && scheme.surface.toARGB32() == 0xFF000000;
    return LiliGlassTone(
      scheme: scheme,
      dark: dark,
      monochrome: monochrome,
      pureBlack: pureBlack,
    );
  }

  final ColorScheme scheme;
  final bool dark;
  final bool monochrome;
  final bool pureBlack;

  Color get ink => scheme.onSurface;

  Color get page => SurfaceLevel.page.colorOf(scheme);

  Color get muted => scheme.onSurface.withValues(alpha: 0.56);

  /// 主题色：墨白主题里与墨色一致，选了狸色时就是那抹颜色。
  Color get accent => scheme.primary;
}

/// 墨白主题里的冷雾配色：淡薰衣草蓝与冰蓝。墨白没有彩色主题色，改用这对
/// 低饱和冷雾来做环境光、柔光和描边高光，让磨砂玻璃在默认主题下也看得出层次；
/// 纯黑（OLED）主题仍然完全收起这些光。
const Color _liliMistLavender = Color(0xFF8EA6EA);
const Color _liliMistIce = Color(0xFF7EC8EC);

Color _mistAccent(LiliGlassTone tone) =>
    tone.dark ? const Color(0xFFA9BDF2) : _liliMistLavender;

Color _hairline(LiliGlassTone tone) => tone.dark
    ? Colors.white.withValues(alpha: 0.20)
    : tone.scheme.onSurface.withValues(alpha: 0.12);

/// 半透明玻璃底色（由上到下渐变），按亮色 / 深色 / 纯黑 AMOLED 分别调校。
List<Color> _glassFill(
  LiliGlassTone tone, {
  bool tinted = false,
  Color? tint,
  double strength = 1,
}) {
  final scheme = tone.scheme;
  final Color top;
  final Color bottom;
  if (tone.pureBlack) {
    top = const Color(0xFF1B1B21).withValues(alpha: 0.86);
    bottom = const Color(0xFF111115).withValues(alpha: 0.82);
  } else if (tone.dark) {
    top = scheme.surfaceContainerHigh.withValues(alpha: 0.64);
    bottom = scheme.surfaceContainer.withValues(alpha: 0.46);
  } else {
    top = Colors.white.withValues(alpha: 0.70 * strength);
    bottom = Colors.white.withValues(alpha: 0.40 * strength);
  }
  if (!tinted || tint == null) {
    return [top, bottom];
  }
  final alpha = tone.pureBlack
      ? 0.22
      : tone.dark
      ? 0.16
      : 0.09;
  return [
    Color.alphaBlend(tint.withValues(alpha: alpha), top),
    Color.alphaBlend(tint.withValues(alpha: alpha * 0.5), bottom),
  ];
}

/// 卡片 / 药丸背面透出来的纯玻璃底（不含渐变），给选中指示块之类叠色用。
Color _glassBaseColor(LiliGlassTone tone) {
  if (tone.pureBlack) {
    return const Color(0xFF15151A).withValues(alpha: 0.86);
  }
  if (tone.dark) {
    return tone.scheme.surfaceContainerHigh.withValues(alpha: 0.58);
  }
  return Colors.white.withValues(alpha: 0.62);
}

/// 背景环境里的柔光圆斑：中心实、边缘化开，不用额外模糊层。
class _AmbientOrb extends StatelessWidget {
  const _AmbientOrb({required this.size, required this.color});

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

/// 页面背景：柔和的主题色渐变 + 1~2 颗模糊光斑。
///
/// 墨白光斑很淡（保持黑白纯粹），纯黑主题完全收起光斑（OLED 纯黑）。
class LiliGlassBackdrop extends StatelessWidget {
  const LiliGlassBackdrop({
    super.key,
    required this.child,
    this.baseColor,
    this.intensity = 1,
  });

  final Widget child;

  /// 不传时用当前主题的页面底色。
  final Color? baseColor;

  /// 环境光强度，0 为关闭（纯色底）。
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final primary = scheme.primary;
    final secondary = scheme.secondary;
    final lift = tone.pureBlack ? 0.0 : intensity;

    // 纯黑 OLED：保持 #000000，不放任何光晕。
    if (tone.pureBlack) {
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF000000)),
          child,
        ],
      );
    }

    // 强度为 0（或调用方要求纯色底）：直接铺当前页面底色。
    if (lift <= 0) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: baseColor ?? tone.page),
          child,
        ],
      );
    }

    final Color orbA;
    final Color orbB;
    final double orbAlphaA;
    final double orbAlphaB;
    final List<Color> gradientColors;

    if (tone.dark) {
      final base = baseColor ?? scheme.surface;
      if (tone.monochrome) {
        // 墨白深空：低饱和冷雾渐变 + 淡薰衣草 / 冰蓝光斑。
        final top = Color.alphaBlend(
          _liliMistLavender.withValues(alpha: 0.10 * lift),
          const Color(0xFF141821),
        );
        final bottom = Color.alphaBlend(
          _liliMistIce.withValues(alpha: 0.08 * lift),
          const Color(0xFF0E1118),
        );
        gradientColors = [top, base, bottom];
        orbA = _liliMistLavender;
        orbB = _liliMistIce;
        orbAlphaA = 0.24 * lift;
        orbAlphaB = 0.18 * lift;
      } else {
        gradientColors = [
          Color.alphaBlend(primary.withValues(alpha: 0.14 * lift), base),
          base,
          Color.alphaBlend(secondary.withValues(alpha: 0.12 * lift), base),
        ];
        orbA = primary;
        orbB = secondary;
        orbAlphaA = 0.34 * lift;
        orbAlphaB = 0.26 * lift;
      }
    } else if (tone.monochrome) {
      // 墨白亮色：珠光冷雾 #E5ECF6 -> #F3F6FB -> #E8EEF7。
      if (baseColor == null) {
        gradientColors = const [
          Color(0xFFE5ECF6),
          Color(0xFFF3F6FB),
          Color(0xFFE8EEF7),
        ];
      } else {
        gradientColors = [
          Color.alphaBlend(
            _liliMistLavender.withValues(alpha: 0.10 * lift),
            baseColor!,
          ),
          baseColor!,
          Color.alphaBlend(
            _liliMistIce.withValues(alpha: 0.10 * lift),
            baseColor!,
          ),
        ];
      }
      orbA = _liliMistLavender;
      orbB = _liliMistIce;
      orbAlphaA = 0.30 * lift;
      orbAlphaB = 0.24 * lift;
    } else {
      // 狸色亮色：珠光底上带主题色的柔和雾面渐变。
      final base = baseColor ?? const Color(0xFFF6F8FC);
      gradientColors = [
        Color.alphaBlend(primary.withValues(alpha: 0.13 * lift), base),
        Color.alphaBlend(Colors.white.withValues(alpha: 0.30), base),
        Color.alphaBlend(secondary.withValues(alpha: 0.12 * lift), base),
      ];
      orbA = primary;
      orbB = secondary;
      orbAlphaA = 0.26 * lift;
      orbAlphaB = 0.20 * lift;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors,
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        Positioned(
          top: -150,
          right: -120,
          child: IgnorePointer(
            child: _AmbientOrb(
              size: 380,
              color: orbA.withValues(alpha: orbAlphaA),
            ),
          ),
        ),
        Positioned(
          bottom: -170,
          left: -140,
          child: IgnorePointer(
            child: _AmbientOrb(
              size: 400,
              color: orbB.withValues(alpha: orbAlphaB),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 圆形柔光晕，给头像 / Logo 这类主角元素垫一层克制的光。
class LiliHalo extends StatelessWidget {
  const LiliHalo({
    super.key,
    required this.size,
    required this.child,
    this.color,
    this.intensity = 1,
    this.stops = const [0.36, 0.68, 1],
  });

  final double size;
  final Widget child;
  final Color? color;
  final double intensity;
  final List<double> stops;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    // 墨白主题用淡薰衣草冷雾代替黑色光晕；纯黑主题完全关闭。
    final tint = color ??
        (tone.monochrome ? _mistAccent(tone) : tone.scheme.primary);
    final alpha = tone.pureBlack
        ? 0.0
        : (tone.dark ? 0.32 : 0.26) *
              intensity *
              (tone.monochrome ? 0.85 : 1.0);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (alpha > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        tint.withValues(alpha: alpha),
                        tint.withValues(alpha: alpha * 0.35),
                        tint.withValues(alpha: 0),
                      ],
                      stops: stops,
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 狸哩磨砂玻璃卡片：真实 [BackdropFilter] 模糊 + 半透明渐变底 +
/// 1.2px 高光描边 + 左上内高光 + 柔和环境阴影；选中 / 强调时描一圈主题色柔光。
class LiliGlassCard extends StatelessWidget {
  const LiliGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.blur = 18,
    this.accent,
    this.active = false,
    this.glow = false,
    this.fill,
    this.borderColor,
    this.highlight = true,
    this.shadow = true,
    this.onTap,
    this.width,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadiusGeometry borderRadius;
  final double blur;

  /// 强调色，默认主题色。
  final Color? accent;

  /// 选中 / 激活：描边与底色带主题色，并透出柔光。
  final bool active;

  /// 不发光的强调卡也可以有光晕（例如主操作按钮）。
  final bool glow;

  /// 显式底色（覆盖默认玻璃渐变），例如给锯齿阴影或纯色卡用。
  final Color? fill;
  final Color? borderColor;
  final bool highlight;
  final bool shadow;
  final VoidCallback? onTap;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final tint = accent ?? scheme.primary;
    final tinted = active && !tone.monochrome;
    final border =
        borderColor ??
        (active
            ? (tone.monochrome
                  ? scheme.onSurface.withValues(alpha: tone.dark ? 0.5 : 0.38)
                  : tint.withValues(alpha: tone.dark ? 0.72 : 0.52))
            : _hairline(tone));
    // 清晰的 1.2px 高光描边 + 柔和环境阴影，让玻璃卡从冷雾背景上浮起来。
    const borderWidth = 1.2;
    final shadows = <BoxShadow>[
      if ((active || glow || (fill != null && active)) && !tone.monochrome)
        BoxShadow(
          color: tint.withValues(alpha: tone.dark ? 0.28 : 0.17),
          blurRadius: 26,
          spreadRadius: 0.5,
        ),
      if (active && tone.monochrome && !tone.pureBlack)
        BoxShadow(
          color: _mistAccent(tone).withValues(alpha: tone.dark ? 0.22 : 0.16),
          blurRadius: 26,
          spreadRadius: 0.5,
        ),
      if (shadow)
        BoxShadow(
          color: Colors.black.withValues(alpha: tone.dark ? 0.28 : 0.055),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
    ];
    Widget card = DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: fill == null
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _glassFill(tone, tinted: tinted, tint: tint),
                    )
                  : null,
              color: fill,
              border: Border.all(color: border, width: borderWidth),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (highlight)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: borderRadius,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(
                                alpha: tone.dark ? 0.16 : 0.62,
                              ),
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(
                                alpha: tone.dark ? 0.02 : 0.10,
                              ),
                            ],
                            stops: const [0, 0.42, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(padding: padding ?? EdgeInsets.zero, child: child),
              ],
            ),
          ),
        ),
      ),
    );
    if (onTap != null) {
      card = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      );
    }
    if (width != null || height != null) {
      card = SizedBox(width: width, height: height, child: card);
    }
    if (margin != null) {
      card = Padding(padding: margin!, child: card);
    }
    return card;
  }
}

/// 磨砂玻璃药丸 / 胶囊：状态标签、延迟值、筛选页签都用它。
class LiliGlassPill extends StatelessWidget {
  const LiliGlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.accent,
    this.active = false,
    this.glow = false,
    this.blur = 12,
    this.borderColor,
    this.fill,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final bool active;
  final bool glow;
  final double blur;
  final Color? borderColor;
  final Color? fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final tint = accent ?? scheme.primary;
    final hasAccent = accent != null;
    final tinted = hasAccent && !tone.monochrome;
    // 墨白主题下的彩色强调用冷雾色来发光，避免变成一团黑色阴影。
    final glowTint = tone.monochrome ? _mistAccent(tone) : tint;
    final monoAccent = hasAccent && tone.monochrome && !tone.pureBlack;
    final border =
        borderColor ??
        (tinted
            ? tint.withValues(alpha: tone.dark ? 0.52 : 0.36)
            : monoAccent
            ? glowTint.withValues(alpha: tone.dark ? 0.42 : 0.30)
            : _hairline(tone));
    final shadows = <BoxShadow>[
      if ((active || glow) && (tinted || monoAccent))
        BoxShadow(
          color: glowTint.withValues(alpha: tone.dark ? 0.28 : 0.20),
          blurRadius: 16,
          spreadRadius: 0.5,
        ),
      BoxShadow(
        color: scheme.shadow.withValues(alpha: tone.dark ? 0.18 : 0.04),
        blurRadius: 10,
        offset: const Offset(0, 3),
      ),
    ];
    const radius = BorderRadius.all(Radius.circular(999));
    Widget pill = DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: fill == null
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _glassFill(
                        tone,
                        tinted: tinted || (active && !tone.monochrome),
                        tint: tint,
                        strength: 0.92,
                      ),
                    )
                  : null,
              color: fill,
              border: Border.all(
                color: border,
                width: active ? 1.2 : 1.0,
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
    if (onTap != null) {
      pill = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: pill,
      );
    }
    return pill;
  }
}

/// 带柔光的圆点，可缓慢呼吸（仅在需要强调时打开，省电）。
class LiliGlowDot extends StatefulWidget {
  const LiliGlowDot({
    super.key,
    this.size = 8,
    this.color,
    this.glow = true,
    this.pulse = false,
  });

  final double size;
  final Color? color;
  final bool glow;
  final bool pulse;

  @override
  State<LiliGlowDot> createState() => _LiliGlowDotState();
}

class _LiliGlowDotState extends State<LiliGlowDot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.pulse) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2200),
      )..repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant LiliGlowDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse != oldWidget.pulse) {
      if (widget.pulse) {
        _controller ??= AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2200),
        );
        _controller!.repeat(reverse: true);
      } else {
        _controller?.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final color = widget.color ?? tone.scheme.primary;
    final glowColor = tone.monochrome && !tone.pureBlack
        ? _mistAccent(tone)
        : color;
    final size = widget.size;
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: widget.glow && !tone.pureBlack
            ? [
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.55),
                  blurRadius: size * 1.5,
                  spreadRadius: size * 0.22,
                ),
              ]
            : null,
      ),
    );
    final controller = _controller;
    if (controller == null || !widget.pulse) {
      return dot;
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      return dot;
    }
    return FadeTransition(
      opacity: Tween<double>(begin: 0.55, end: 1).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeInOut),
      ),
      child: dot,
    );
  }
}

/// 状态徽章：柔光圆点 + 胶囊文字，例如「现在：狸哩在陪你」。
class LiliStatusBadge extends StatelessWidget {
  const LiliStatusBadge({
    super.key,
    required this.label,
    this.color,
    this.active = true,
    this.glow = true,
    this.pulse = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
  });

  final String label;
  final Color? color;
  final bool active;
  final bool glow;
  final bool pulse;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final dotColor = color ?? (active ? tone.scheme.primary : tone.muted);
    return LiliGlassPill(
      accent: active ? dotColor : null,
      active: active,
      glow: glow && active,
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LiliGlowDot(
            size: 7,
            color: dotColor,
            glow: glow && active,
            pulse: pulse && active,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: active ? tone.ink : tone.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 工具页 / 设置页的柔和图标徽章：主题色低饱和渐变玻璃 + 1.2px 描边。
class LiliGlassIconBadge extends StatelessWidget {
  const LiliGlassIconBadge({
    super.key,
    required this.glyph,
    this.size = 36,
    this.iconSize = 19,
    this.accent,
    this.radius = 12,
  });

  final Glyph glyph;
  final double size;
  final double iconSize;
  final Color? accent;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final useMist = tone.monochrome && !tone.pureBlack;
    final tint = accent ?? (useMist ? _mistAccent(tone) : scheme.primary);
    final iconColor = tone.monochrome ? tone.ink : tint;
    final base = _glassBaseColor(tone);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              tint.withValues(
                alpha: tone.monochrome
                    ? (useMist ? 0.16 : 0.10)
                    : (tone.dark ? 0.22 : 0.14),
              ),
              base,
            ),
            Color.alphaBlend(
              tint.withValues(
                alpha: tone.monochrome
                    ? (useMist ? 0.05 : 0.03)
                    : (tone.dark ? 0.08 : 0.05),
              ),
              base,
            ),
          ],
        ),
        border: Border.all(
          color: tint.withValues(
            alpha: tone.monochrome
                ? (useMist ? 0.30 : 0.16)
                : (tone.dark ? 0.34 : 0.24),
          ),
          width: 1.2,
        ),
        boxShadow: tone.pureBlack
            ? null
            : [
                BoxShadow(
                  color: tint.withValues(
                    alpha: tone.monochrome
                        ? (useMist ? 0.20 : 0.0)
                        : (tone.dark ? 0.18 : 0.10),
                  ),
                  blurRadius: 10,
                ),
              ],
      ),
      child: GlyphIcon(glyph, size: iconSize, color: iconColor),
    );
  }
}

/// 延迟对应的语义色：墨白主题保持黑白（失败用主题错误色），狸色主题用
/// 低饱和的薄荷 / 天蓝 / 蜜黄 / 珊瑚四档，配合延迟药丸用。
Color liliDelayColor(BuildContext context, int? delay) {
  final tone = LiliGlassTone.of(context);
  final scheme = tone.scheme;
  if (delay == null) {
    return scheme.onSurface.withValues(alpha: 0.55);
  }
  if (delay <= 0) {
    return scheme.error;
  }
  if (tone.monochrome) {
    return scheme.onSurface;
  }
  final dark = tone.dark;
  if (delay <= 80) {
    return dark ? const Color(0xFF63E6C4) : const Color(0xFF149A7C);
  }
  if (delay <= 150) {
    return dark ? const Color(0xFF86CCFF) : const Color(0xFF1E86C4);
  }
  if (delay <= 250) {
    return dark ? const Color(0xFFF6C96B) : const Color(0xFFB57A14);
  }
  return dark ? const Color(0xFFFF9C8C) : const Color(0xFFCF534A);
}

/// 底部悬浮胶囊导航的一项。
class LiliDockItem {
  const LiliDockItem({required this.glyph, required this.label});

  final Glyph glyph;
  final String label;
}

/// 磨砂玻璃悬浮底部导航：胶囊底 + 柔和滑动选中药丸。
///
/// 布局尺寸与原先的 [NavigationDock] 相近（高度 64、外边距 20），
/// 调用方用 [insetOf] 给滚动内容留出底部空间。
class LiliGlassDock extends StatelessWidget {
  const LiliGlassDock({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const double barHeight = 64;
  static const double edgeMargin = 20;
  static const double shadowRoom = 10;

  static double heightOf(BuildContext context) =>
      barHeight + MediaQuery.textScalerOf(context).scale(11) - 11;

  static double bottomMarginOf(BuildContext context) =>
      math.max(edgeMargin, MediaQuery.paddingOf(context).bottom);

  static double insetOf(BuildContext context) =>
      heightOf(context) + bottomMarginOf(context) + shadowRoom;

  final List<LiliDockItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final height = heightOf(context);
    final count = items.length;
    final activeColor = tone.monochrome ? scheme.onSurface : scheme.primary;
    return SizedBox(
      width: double.infinity,
      height: shadowRoom + height + bottomMarginOf(context),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          edgeMargin,
          shadowRoom,
          edgeMargin,
          bottomMarginOf(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              height: height,
              child: LiliGlassCard(
                borderRadius: BorderRadius.circular(999),
                blur: 24,
                padding: EdgeInsets.zero,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cell = constraints.maxWidth / math.max(count, 1);
                    final activeIndex = count == 0
                        ? 0
                        : selectedIndex.clamp(0, count - 1);
                    final indicatorAlpha = tone.monochrome
                        ? (tone.dark ? 0.18 : 0.10)
                        : (tone.dark ? 0.26 : 0.15);
                    final indicatorBase = _glassBaseColor(tone);
                    return Stack(
                      children: [
                        if (count > 0)
                          AnimatedPositioned(
                            duration: midDuration,
                            curve: Curves.easeOutCubic,
                            left: cell * activeIndex + 4,
                            top: 4,
                            width: math.max(cell - 8, 0),
                            height: math.max(constraints.maxHeight - 8, 0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.alphaBlend(
                                      activeColor.withValues(
                                        alpha: indicatorAlpha,
                                      ),
                                      indicatorBase,
                                    ),
                                    Color.alphaBlend(
                                      activeColor.withValues(
                                        alpha: indicatorAlpha * 0.45,
                                      ),
                                      indicatorBase,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: activeColor.withValues(
                                    alpha: tone.monochrome
                                        ? 0.24
                                        : (tone.dark ? 0.55 : 0.34),
                                  ),
                                  width: 1,
                                ),
                                boxShadow: tone.monochrome
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: activeColor.withValues(
                                            alpha: tone.dark ? 0.26 : 0.16,
                                          ),
                                          blurRadius: 16,
                                          spreadRadius: 1,
                                        ),
                                      ],
                              ),
                            ),
                          ),
                        Positioned.fill(
                          child: Row(
                            children: [
                              for (final (i, item) in items.indexed)
                                Expanded(
                                  child: _LiliDockButton(
                                    item: item,
                                    selected: i == activeIndex,
                                    onTap: () => onSelected(i),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiliDockButton extends StatelessWidget {
  const _LiliDockButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final LiliDockItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final active = tone.monochrome ? scheme.onSurface : scheme.primary;
    final color = selected ? active : scheme.onSurface.withValues(alpha: 0.55);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: selected ? 1 : 0),
              duration: midDuration,
              curve: Curves.easeOutCubic,
              builder: (context, fill, _) =>
                  GlyphIcon(item.glyph, size: 24, color: color, fill: fill),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.2,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                letterSpacing: 0.2,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 固定在屏幕底边的磨砂玻璃导航栏（关闭悬浮胶囊时使用）。
class LiliGlassFixedNavBar extends StatelessWidget {
  const LiliGlassFixedNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<LiliDockItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _glassFill(tone),
            ),
            border: Border(top: BorderSide(color: _hairline(tone), width: 1)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(
                            alpha: tone.dark ? 0.08 : 0.45,
                          ),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.4],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  top: 8,
                  bottom: math.max(10, bottom),
                ),
                child: Row(
                  children: [
                    for (final (index, item) in items.indexed)
                      Expanded(
                        child: _LiliFixedBarButton(
                          item: item,
                          selected: index == selectedIndex,
                          onTap: () => onSelected(index),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiliFixedBarButton extends StatelessWidget {
  const _LiliFixedBarButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final LiliDockItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = LiliGlassTone.of(context);
    final scheme = tone.scheme;
    final active = tone.monochrome ? scheme.onSurface : scheme.primary;
    final color = selected ? active : scheme.onSurface.withValues(alpha: 0.55);
    final fill = tone.monochrome
        ? scheme.onSurface.withValues(alpha: tone.dark ? 0.14 : 0.08)
        : active.withValues(alpha: tone.dark ? 0.20 : 0.12);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: midDuration,
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: selected ? fill : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? active.withValues(
                            alpha: tone.monochrome
                                ? 0.22
                                : (tone.dark ? 0.5 : 0.3),
                          )
                        : Colors.transparent,
                    width: 1,
                  ),
                  boxShadow: selected && !tone.monochrome
                      ? [
                          BoxShadow(
                            color: active.withValues(
                              alpha: tone.dark ? 0.24 : 0.14,
                            ),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: selected ? 1 : 0),
                  duration: midDuration,
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) =>
                      GlyphIcon(item.glyph, size: 24, color: color, fill: value),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  letterSpacing: 0.2,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
