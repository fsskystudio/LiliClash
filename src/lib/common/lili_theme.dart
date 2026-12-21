import 'package:flutter/widgets.dart';

import 'constant.dart';

/// 狸哩的十种颜色。第一个“墨白”是狸哩clash 默认的纯白 / 纯黑；其余取自
/// 狸哩头像上的紫发、眼睛、鱼鳍和身边的海水，再加上腮红与几样日常小物。
enum LiliAccent {
  ink(liliInkColor),
  lilac(liliLilacColor),
  violet(liliVioletColor),
  fin(liliFinColor),
  tide(liliTideColor),
  blush(liliBlushColor),
  coral(liliCoralColor),
  honey(liliHoneyColor),
  mint(liliMintColor),
  star(liliStarColor);

  const LiliAccent(this.color);

  final int color;

  /// 颜色对应的狸色，用户自定义的颜色返回 null。
  static LiliAccent? match(int? color) {
    if (color == null) {
      return null;
    }
    for (final accent in values) {
      if (accent.color == color) {
        return accent;
      }
    }
    return null;
  }
}

/// 墨白（纯黑、纯白）走狸哩clash 自己的纯色主题，其余颜色走 Material 3
/// 配色。genColorScheme 用同一个判断。
bool isLiliMonochromeColor(Color color) {
  final rgb = color.toARGB32() & 0x00FFFFFF;
  return rgb == 0x000000 || rgb == 0xFFFFFF;
}
