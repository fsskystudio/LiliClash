part of '../state.dart';

typedef DynamicColorSeeds = ({
  Color? lightSeed,
  Color? darkSeed,
  Color accentColor,
});

extension DynamicColorSeedsExt on DynamicColorSeeds {
  Color seedOf(Brightness brightness) =>
      switch (brightness) {
        Brightness.light => lightSeed,
        Brightness.dark => darkSeed,
      } ??
      accentColor;
}

@Riverpod(keepAlive: true)
class DynamicColor extends _$DynamicColor {
  @override
  DynamicColorSeeds build() {
    return (
      lightSeed: null,
      darkSeed: null,
      accentColor: const Color(defaultPrimaryColor),
    );
  }

  void seed({Color? lightSeed, Color? darkSeed, required Color accentColor}) {
    state = (
      lightSeed: lightSeed,
      darkSeed: darkSeed,
      accentColor: accentColor,
    );
  }
}

@riverpod
ColorScheme genColorScheme(
  Ref ref,
  Brightness brightness, {
  Color? color,
  bool ignoreConfig = false,
  bool? pureBlack,
}) {
  final themeSetting = ref.watch(
    themeSettingProvider.select(
      (state) => (
        primaryColor: state.primaryColor,
        colorStyle: state.colorStyle,
        pureBlack: state.pureBlack,
      ),
    ),
  );
  final dynamicColor = ref.watch(dynamicColorProvider);
  final Color seedColor;
  if (color == null &&
      (ignoreConfig == true || themeSetting.primaryColor == null)) {
    seedColor = dynamicColor.seedOf(brightness);
  } else {
    seedColor = color ?? Color(themeSetting.primaryColor!);
  }
  final isPureBlack = pureBlack ?? themeSetting.pureBlack;
  final scheme = _cachedColorScheme(
    seedColor,
    brightness,
    themeSetting.colorStyle,
    isPureBlack,
  );
  if (isLiliMonochromeColor(seedColor)) {
    return _pureBlackWhiteScheme(scheme, pureBlack: isPureBlack);
  }
  return scheme;
}

const _maxCachedColorSchemes = 64;

final _colorSchemes = <(Color, Brightness, ColorStyle, bool), ColorScheme>{};

ColorScheme _cachedColorScheme(
  Color seedColor,
  Brightness brightness,
  ColorStyle style,
  bool pureBlack,
) {
  final key = (seedColor, brightness, style, pureBlack);
  final colorScheme =
      _colorSchemes.remove(key) ??
      seededColorScheme(
        seedColor: seedColor,
        brightness: brightness,
        style: style,
      ).toPureBlack(pureBlack);
  _colorSchemes[key] = colorScheme;
  if (_colorSchemes.length > _maxCachedColorSchemes) {
    _colorSchemes.remove(_colorSchemes.keys.first);
  }
  return colorScheme;
}

typedef WindowBlurRequest = ({bool enabled, Brightness brightness, Color tint});

@riverpod
WindowBlurRequest windowBlurRequest(Ref ref) {
  final enabled = ref.watch(
    themeSettingProvider.select((state) => state.sidebarBlur),
  );
  final brightness = ref.watch(currentBrightnessProvider);
  final colorScheme = ref.watch(genColorSchemeProvider(brightness));
  return (
    enabled: enabled,
    brightness: brightness,
    tint: colorScheme.surfaceContainer,
  );
}

@riverpod
Brightness currentBrightness(Ref ref) {
  final themeMode = ref.watch(
    themeSettingProvider.select((state) => state.themeMode),
  );
  final systemBrightness = ref.watch(systemBrightnessProvider);
  return switch (themeMode) {
    ThemeMode.system => systemBrightness,
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
  };
}

/// 狸哩clash 的墨白主题：白底黑墨、黑底白墨，不混色相；功能色
/// （error/success/warning）保留。深色下“深空”让卡片一层层微微浮起，
/// “纯黑”把所有表面收成 #000，OLED 屏更省电。
ColorScheme _pureBlackWhiteScheme(
  ColorScheme scheme, {
  required bool pureBlack,
}) {
  final dark = scheme.brightness == Brightness.dark;
  final ground = dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  final ink = dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  final deep = dark && !pureBlack;
  final surface = deep ? const Color(0xFF121214) : ground;
  final bright = deep ? const Color(0xFF1C1C1F) : ground;
  final lowest = deep ? const Color(0xFF0D0D0F) : ground;
  final low = deep ? const Color(0xFF18181B) : ground;
  final container = deep ? const Color(0xFF1F1F23) : ground;
  final high = deep ? const Color(0xFF2A2A2F) : ground;
  final highest = deep ? const Color(0xFF34343A) : ground;
  final plate = deep ? high : ground;
  return scheme.copyWith(
    primary: ink,
    onPrimary: ground,
    primaryContainer: deep ? high : ground,
    onPrimaryContainer: ink,
    primaryFixed: deep ? high : ground,
    secondary: ink,
    secondaryContainer: deep ? high : ground,
    onSecondaryContainer: ink,
    tertiary: ink,
    tertiaryContainer: deep ? high : ground,
    onTertiaryContainer: ink,
    surface: surface,
    surfaceBright: bright,
    surfaceContainerLowest: lowest,
    surfaceContainerLow: low,
    surfaceContainer: container,
    surfaceContainerHigh: high,
    surfaceContainerHighest: highest,
    onSurface: ink,
    onSurfaceVariant: ink,
    inverseSurface: ground,
    onInverseSurface: ink,
    inversePrimary: ink,
    glyphFills: GlyphFills((_) => (plate, ink)),
    outline: ink,
    outlineVariant: deep
        ? const Color(0xFF3A3A41)
        : (dark ? const Color(0xFF2E2E2E) : const Color(0xFFE3E3E3)),
    shadow: const Color(0xFF000000),
    scrim: const Color(0xFF000000),
  );
}
