<div align="center">

# LiliClash · 狸哩clash

**简洁、顺手的 Android Clash 客户端 —— 安装即用，国内应用默认直连。**

[![Latest Release](https://img.shields.io/github/v/release/fsskystudio/LiliClash?style=for-the-badge&label=Latest%20Release&color=3b82f6)](https://github.com/fsskystudio/LiliClash/releases/latest)
[![Platform](https://img.shields.io/badge/Platform-Android%207.0%2B%20%C2%B7%20arm64-3ddc84?style=for-the-badge&logo=android&logoColor=white)](#-系统要求)
[![Price](https://img.shields.io/badge/Price-Free-22c55e?style=for-the-badge)](#-系统要求)
[![License](https://img.shields.io/badge/License-GPL--3.0-8b5cf6?style=for-the-badge)](https://github.com/fsskystudio/LiliClash)

<br>

### ⬇️ [下载最新版](https://github.com/fsskystudio/LiliClash/releases/latest) · [安卓 APK](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash.apk) · [Windows 安装包](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash-windows-amd64-setup.exe) · [Windows 免安装版](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash-windows-amd64.zip)

</div>

---

## 📦 系统要求

| 项目 | 详情 |
| --- | --- |
| 当前版本 | **v0.9.9**（2026-12-20 发布） |
| 安装包 | `lili-clash.apk` · 约 51 MB（50.4 MiB · 52,796,072 字节） |
| 处理器架构 | arm64-v8a |
| 系统版本 | Android 7.0 及以上 |
| 费用 | 免费 |

## 🚀 下载与安装

1. 前往 [Releases 最新版](https://github.com/fsskystudio/LiliClash/releases/latest)，或直接下载 [`lili-clash.apk`](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash.apk)
2. 打开安装包，按系统提示允许「安装未知来源应用」并完成安装
3. 在 App 内添加订阅链接（也可以扫码导入），回到首页点击连接按钮
4. 首次连接时，在系统弹窗中授予 VPN 权限即可

> [!WARNING]
> **旧版本无法覆盖升级（2026-12-19 之前的版本）**
>
> 旧版安装包使用了不同的签名，直接覆盖安装会失败。请先按以下步骤迁移：
> 1. 打开旧版，进入 **我的 → 配置包导出**，备份订阅配置
> 2. 卸载旧版
> 3. 安装 v0.9.9，然后导入刚才的备份
>
> 从 v0.9.8 开始签名固定，之后的版本都可以直接覆盖更新。

### 🪟 Windows 桌面版

适用 Windows 10 / 11（64 位），与安卓版同一个 v0.9.9 Release：

- **安装版（推荐）**：[`lili-clash-windows-amd64-setup.exe`](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash-windows-amd64-setup.exe)（约 40 MB）—— 运行安装向导，按提示完成安装（需要管理员权限）
- **免安装版**：[`lili-clash-windows-amd64.zip`](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.9/lili-clash-windows-amd64.zip)（约 57 MB）—— 解压后运行 `LiliClash.exe`

## ✨ 本版更新（v0.9.9）

- **全新磨砂玻璃视觉与「狸色」主题**：珠光冷雾磨砂玻璃风格，主页与「我的」页焕新（动态头像光环、状态胶囊、仪表盘与 2×2 Bento 快捷磁贴）；新增 10 款「狸色」主题与实时试色卡，支持浅色 / 深色 / 自动、纯黑 OLED 模式及悬浮 / 固定底栏
- **全新「加速与分流」能力**：防 UDP/QUIC 限速、连接 / 切网自动测速选最优、大流量 CDN 直连分流、订阅覆写开关 + Redir-Host 真实 IP 模式
- **稳定性与细节修复**：链式代理环检测与有效性校验、可信 Wi-Fi 防抢开关、局域网共享权限与 `tun0` 排除、通知小图标、检查更新节流提示、报错抽屉精准归类、顶栏与仪表盘对齐修复，以及 `--beta` 独立共存测试版构建

## ✨ 功能概览

| 功能 | 说明 |
| --- | --- |
| **磨砂玻璃界面** | 珠光冷雾磨砂玻璃风格，动态头像光环、状态胶囊与 2×2 Bento 快捷磁贴 |
| **狸色主题** | 10 款「狸色」主题预设与实时试色卡、自定义取色；浅色 / 深色 / 自动、纯黑 OLED、悬浮 / 固定底栏 |
| **加速与分流** | 防 UDP/QUIC 限速、连接 / 切网自动测速选最优、大流量 CDN 直连分流 |
| **订阅覆写** | 自己的分流规则与 DNS 设置会合并进订阅，更新订阅时不会被覆盖；可随时开关覆写，或切换 Redir-Host 真实 IP 模式 |
| **分应用代理** | 内置 40 个国内常用应用（微信、支付宝、美团、网银、国服游戏等）黑名单，默认直连不绕代理 |
| **智能选路** | 支持并发拨号、自动挑选低延迟节点与 fake-ip 解析 |
| **一键测速** | 批量测试全部节点延迟，并自动切换到当前最快节点 |
| **桌面小组件** | 在桌面直接查看状态、一键开关；通知栏快捷开关同样可用 |
| **扫码导入** | 扫描二维码即可添加订阅，省去复制粘贴链接 |
| **节点收藏** | 常用节点可标星置顶，订阅更新后收藏仍然保留 |
| **局域网共享** | 手机开启代理，同一网络下的平板、电脑填入手机 IP 与端口即可共用 |
| **断网急救** | 网络异常时一键断开旧连接、清除 DNS 缓存并重启内核 |
| **动态头像** | 首页角色随作息变化，吃早餐、喝可乐、睡觉都有不同状态 |

## 🔐 文件校验

当前版本 **v0.9.9** 的 `lili-clash.apk`：

```text
SHA-256: da5acc0b06662d1fe4e69603a80b16b5b9cf9c84b9fa1c2c6fdfd7b428ce6a05
```

Windows 版 **v0.9.9**：

```text
SHA-256 (lili-clash-windows-amd64-setup.exe): 6fc0a709e20d4699916cb7a61c2da7f133fa04e98fbe585c7c9e0a7738683677
SHA-256 (lili-clash-windows-amd64.zip):        6a5f1625ff27e7bb099a02d6b4395aeb9a977c4656d2ed51c4a99e331239891f
```

校验命令：

```bash
# Linux / macOS
sha256sum lili-clash.apk
```

```powershell
# Windows PowerShell
Get-FileHash .\lili-clash.apk -Algorithm SHA256
Get-FileHash .\lili-clash-windows-amd64-setup.exe -Algorithm SHA256
```

校验结果应与上面的 SHA-256 完全一致。每个版本的校验值也会写在对应的 Release 说明里。

## ℹ️ 关于 LiliClash

> [!NOTE]
> LiliClash（狸哩clash）是 FS sky 为狸哩打造的免费 Android 代理客户端，基于 [FlClash](https://github.com/chen08209/FlClash) 二次开发，使用 Concord 内核。配置格式与 Clash Meta / Mihomo 一脉相承，主流的机场订阅可以直接导入使用。

- 可作为 Clash for Android、ClashMetaForAndroid（CMFA）的替代选择
- 官方页面：<https://lili.fsskystudio.com/clash.html>
- 作者 X：[@Love_Tifa_01](https://x.com/Love_Tifa_01)
- 问题反馈：[GitHub Issues](https://github.com/fsskystudio/LiliClash/issues)

## 📄 许可

本项目基于 FlClash 二次开发，遵循 GPL-3.0 开源许可。

## ☕ 赞赏支持

<div align="center">

<img src="docs/donate-qr.png" width="180" alt="赞赏支持狸哩" />

感谢你支持狸哩，让狸哩陪伴更久远

</div>

<div align="center">

**如果 LiliClash 对你有帮助，欢迎点个 ⭐ Star**

</div>
