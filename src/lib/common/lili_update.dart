import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/dialog.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// 狸哩clash 自有远程更新检查：只查狸哩官网的版本文件，
/// 不查上游 FlClash 发布（会把定制版覆盖成原版）。
const _versionUrl = 'https://lili.fsskystudio.com/clash-version.json';
const _downloadPage = 'https://lili.fsskystudio.com/clash.html';
const _downloadUrlPrefixes = <String>[
  'https://lili.fsskystudio.com/',
  'https://github.com/fsskystudio/LiliClash/',
];
const _lastCheckKey = 'lili_update_last_check';
const _dismissedCodeKey = 'lili_update_dismissed_code';
const _dismissedAtKey = 'lili_update_dismissed_at';
const _throttle = Duration(hours: 12);
const _dismissCooldown = Duration(days: 1);

bool _checking = false;

/// 启动时静默查（节流 12 小时）；[manual] 为关于页手动查，
/// 无新版也给反馈，网络失败也提示。失败一律不抛。
Future<void> checkLiliUpdate({bool manual = false}) async {
  if (_checking) {
    // 手动点了一次但上一次检查还在进行：给个反馈，别默默吞掉点击。
    if (manual) await _alert('检查更新', '正在检查，请稍候…');
    return;
  }
  _checking = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!manual) {
      final last = prefs.getInt(_lastCheckKey) ?? 0;
      if (now - last < _throttle.inMilliseconds) return;
      // 等首页挂载完再弹，避免启动早期无 context。
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    final info = await _fetchVersion();
    if (info == null) {
      if (manual) await _alert('检查更新', '暂时查不到新版本信息，稍后再试。');
      return;
    }
    // 只有真的拿到版本信息才算一次检查成功，失败不记节流时间。
    await prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);
    final currentCode =
        int.tryParse(globalState.packageInfo.buildNumber) ?? 0;
    final remoteCode = int.tryParse('${info['versionCode']}') ?? 0;
    if (remoteCode <= currentCode) {
      if (manual) {
        await _alert(
          '检查更新',
          '已是最新版本 v${globalState.packageInfo.version}。',
        );
      }
      return;
    }
    if (!manual &&
        prefs.getInt(_dismissedCodeKey) == remoteCode &&
        now - (prefs.getInt(_dismissedAtKey) ?? 0) <
            _dismissCooldown.inMilliseconds) {
      return;
    }
    final versionName = info['versionName'] as String? ?? '';
    final notes = info['notes'] as String? ?? '';
    final accepted = await dialogs.showMessage(
      title: '发现新版本',
      message: TextSpan(
        text: '狸哩clash v$versionName 已发布。'
            '${notes.isEmpty ? '' : '\n\n$notes'}',
      ),
      confirmText: '去下载',
      cancelText: '稍后',
    );
    if (accepted == true) {
      final rawUrl = info['downloadUrl'] as String? ?? '';
      final url = _isAllowedDownloadUrl(rawUrl) ? rawUrl : _downloadPage;
      await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } else {
      await prefs.setInt(_dismissedCodeKey, remoteCode);
      await prefs.setInt(_dismissedAtKey, now);
    }
  } catch (_) {
    // 静默失败，不打扰使用。
  } finally {
    _checking = false;
  }
}

Future<void> _alert(String title, String text) {
  return dialogs.showAlert(title: title, message: TextSpan(text: text));
}

/// 下载链接只允许狸哩官网或指定 GitHub 仓库，防止版本文件被篡改后
/// 把用户引到别处下载。
bool _isAllowedDownloadUrl(String url) {
  if (!_downloadUrlPrefixes.any(url.startsWith)) return false;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
    return false;
  }
  if (uri.host == 'lili.fsskystudio.com') return true;
  return uri.host == 'github.com' &&
      uri.path.startsWith('/fsskystudio/LiliClash/');
}

Future<Map<String, dynamic>?> _fetchVersion() async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.parse(
      '$_versionUrl?t=${DateTime.now().millisecondsSinceEpoch}',
    );
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close().timeout(
      const Duration(seconds: 10),
    );
    if (response.statusCode != 200) return null;
    final body = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return null;
    // 版本文件里顶层字段是 Android 的；桌面端只认各自的平台块，
    // 缺失时返回 null，绝不能回退到顶层的 Android .apk 信息。
    if (Platform.isWindows) {
      final windows = decoded['windows'];
      return windows is Map ? Map<String, dynamic>.from(windows) : null;
    }
    if (Platform.isMacOS) {
      final macos = decoded['macos'];
      return macos is Map ? Map<String, dynamic>.from(macos) : null;
    }
    if (Platform.isLinux) {
      final linux = decoded['linux'];
      return linux is Map ? Map<String, dynamic>.from(linux) : null;
    }
    final android = decoded['android'];
    if (android is Map) {
      return Map<String, dynamic>.from(android);
    }
    // 旧格式版本文件没有 android 块，保持原样兼容。
    return decoded;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
