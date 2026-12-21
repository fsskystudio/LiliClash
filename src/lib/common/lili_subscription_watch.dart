// 狸哩clash 订阅流量/到期提醒。
//
// 判定：剩余流量 < 总量 10% 或 < 1GB（总量本身 <= 1GB 时只看百分比，
// 否则小流量订阅一开通就天天提醒），或到期剩余 <= 3 天（含已过期）。
// 同一订阅同一天只提醒一次，日期记在 shared_preferences。
// 开关 key 与设置页共用：lili_sub_reminder_enabled，默认 true。
//
// 系统通知走原生 app 通道 notifySubscription（AppPlugin 新增），
// 与 App 内横幅同源、同一天去重。

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dialog.dart';
import 'num.dart';
import 'print.dart';
import 'system.dart';

/// 设置页开关与本文件共用的 shared_preferences key，默认 true。
/// 唯一定义在这里；lili_trusted_wifi.dart 不再重复定义。
const liliSubReminderEnabledKey = 'lili_sub_reminder_enabled';

const _lastRemindedPrefix = 'lili_sub_reminder_last_';
const _oneGb = 1024 * 1024 * 1024;
const _lowTrafficFraction = 0.10;
const _expiringSoonDays = 3;

/// 一条订阅的低流量/临期判定结果。
class LiliSubscriptionWarning {
  const LiliSubscriptionWarning({
    required this.profile,
    required this.lowTraffic,
    required this.expiringSoon,
    this.remainingBytes,
    this.remainingFraction,
    this.daysLeft,
  });

  final Profile profile;
  final bool lowTraffic;
  final bool expiringSoon;

  /// 剩余字节（可为负，表示已超量）；总量未知时为 null。
  final int? remainingBytes;

  /// 剩余占比 0~1；总量未知时为 null。
  final double? remainingFraction;

  /// 到期剩余天数（向下取整、最小 0，与配置页卡片显示口径一致）；
  /// 无到期时间时为 null。
  final int? daysLeft;

  bool get expired => daysLeft == 0 && expiringSoon;

  /// 一行提醒文案，如「机场A：剩余流量 0.8GB（8%），3 天后到期」。
  String get message {
    final parts = <String>[];
    if (lowTraffic && remainingBytes != null) {
      final remaining = remainingBytes! < 0 ? 0 : remainingBytes!;
      final percent = remainingFraction == null
          ? ''
          : '（${(remainingFraction! * 100).round()}%）';
      parts.add('剩余流量 ${remaining.traffic.show}$percent');
    }
    if (expiringSoon && daysLeft != null) {
      parts.add(daysLeft == 0 ? '已到期或今天到期' : '$daysLeft 天后到期');
    }
    return '${profile.realLabel}：${parts.join('，')}';
  }
}

/// 纯判定，不读偏好、不弹提醒。无风险或无订阅信息时返回 null。
LiliSubscriptionWarning? liliSubscriptionWarningFor(
  Profile profile, {
  DateTime? now,
}) {
  if (profile.type != ProfileType.url) return null;
  final info = profile.subscriptionInfo;
  if (info == null) return null;

  int? remainingBytes;
  double? remainingFraction;
  var lowTraffic = false;
  if (info.total > 0) {
    remainingBytes = info.total - info.upload - info.download;
    remainingFraction = (remainingBytes / info.total).clamp(0.0, 1.0);
    lowTraffic =
        remainingFraction < _lowTrafficFraction ||
        (info.total > _oneGb && remainingBytes < _oneGb);
  }

  int? daysLeft;
  var expiringSoon = false;
  final expire = info.expireDate;
  if (expire != null) {
    final days = expire.difference(now ?? DateTime.now()).inDays;
    daysLeft = days < 0 ? 0 : days;
    expiringSoon = daysLeft <= _expiringSoonDays;
  }

  if (!lowTraffic && !expiringSoon) return null;
  return LiliSubscriptionWarning(
    profile: profile,
    lowTraffic: lowTraffic,
    expiringSoon: expiringSoon,
    remainingBytes: remainingBytes,
    remainingFraction: remainingFraction,
    daysLeft: daysLeft,
  );
}

/// 全部订阅的当前风险（配置页顶部提醒条用，不受每日去重限制）。
List<LiliSubscriptionWarning> liliSubscriptionWarnings(
  Iterable<Profile> profiles, {
  DateTime? now,
}) => [
  for (final profile in profiles)
    ?liliSubscriptionWarningFor(profile, now: now),
];

Future<bool> liliSubReminderEnabled() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(liliSubReminderEnabledKey) ?? true;
  } catch (_) {
    return true;
  }
}

String _todayKey(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-'
    '${now.month.toString().padLeft(2, '0')}-'
    '${now.day.toString().padLeft(2, '0')}';

/// 检查全部订阅并弹 App 内横幅提醒：开关关着不弹；同一订阅同一天
/// 只弹一次（shared_preferences 记日期）。多条风险合并成一条横幅。
/// 返回本次实际提醒的条目。
Future<List<LiliSubscriptionWarning>> liliCheckSubscriptionReminders(
  Iterable<Profile> profiles, {
  DateTime? now,
}) async {
  final warnings = liliSubscriptionWarnings(profiles, now: now);
  if (warnings.isEmpty) return const [];
  final SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (error) {
    commonPrint.log(
      'subscription reminder: preferences unavailable: $error',
      logLevel: LogLevel.warning,
    );
    return const [];
  }
  if (!(prefs.getBool(liliSubReminderEnabledKey) ?? true)) return const [];

  final today = _todayKey(now ?? DateTime.now());
  final fresh = [
    for (final warning in warnings)
      if (prefs.getString('$_lastRemindedPrefix${warning.profile.id}') != today)
        warning,
  ];
  if (fresh.isEmpty) return const [];

  // 先记日期再弹：横幅被别的提示顶掉也不在同一天反复刷。
  for (final warning in fresh) {
    await prefs.setString('$_lastRemindedPrefix${warning.profile.id}', today);
  }
  final message = fresh.map((warning) => warning.message).join('；');
  dialogs.showBanner('订阅提醒：$message', level: BannerLevel.warning);
  // 系统通知走 Android 的 app 通道（AppPlugin.notifySubscription）；桌面端
  // 没有这个通道，只弹 App 内横幅，不去调 MethodChannel 也不打警告日志。
  if (system.isAndroid) {
    try {
      await const MethodChannel('$packageName/app').invokeMethod(
        'notifySubscription',
        {'title': '狸哩clash 订阅提醒', 'message': message},
      );
    } catch (error) {
      commonPrint.log(
        'subscription system notification failed: $error',
        logLevel: LogLevel.warning,
      );
    }
  }
  return fresh;
}
