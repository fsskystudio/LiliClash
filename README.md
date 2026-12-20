<div align="center">

# LiliClash · 狸哩clash

**简洁、顺手的 Android Clash 客户端 —— 安装即用，国内应用默认直连。**

[![Latest Release](https://img.shields.io/github/v/release/fsskystudio/LiliClash?style=for-the-badge&label=Latest%20Release&color=3b82f6)](https://github.com/fsskystudio/LiliClash/releases/latest)
[![Platform](https://img.shields.io/badge/Platform-Android%207.0%2B%20%C2%B7%20arm64-3ddc84?style=for-the-badge&logo=android&logoColor=white)](#-系统要求)
[![Price](https://img.shields.io/badge/Price-Free-22c55e?style=for-the-badge)](#-系统要求)
[![License](https://img.shields.io/badge/License-GPL--3.0-8b5cf6?style=for-the-badge)](https://github.com/fsskystudio/LiliClash)

<br>

### ⬇️ [下载最新版](https://github.com/fsskystudio/LiliClash/releases/latest) · [直接下载 APK](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.8/lili-clash.apk)

</div>

---

## 📦 系统要求

| 项目 | 详情 |
| --- | --- |
| 当前版本 | **v0.9.8**（2026-12-19 发布） |
| 安装包 | `lili-clash.apk` · 约 51 MB（50.3 MiB） |
| 处理器架构 | arm64-v8a |
| 系统版本 | Android 7.0 及以上 |
| 费用 | 免费 |

## 🚀 下载与安装

1. 前往 [Releases 最新版](https://github.com/fsskystudio/LiliClash/releases/latest)，或直接下载 [`lili-clash.apk`](https://github.com/fsskystudio/LiliClash/releases/download/v0.9.8/lili-clash.apk)
2. 打开安装包，按系统提示允许「安装未知来源应用」并完成安装
3. 在 App 内添加订阅链接（也可以扫码导入），回到首页点击连接按钮
4. 首次连接时，在系统弹窗中授予 VPN 权限即可

> [!WARNING]
> **旧版本无法覆盖升级（2026-12-19 之前的版本）**
>
> 旧版安装包使用了不同的签名，直接覆盖安装会失败。请先按以下步骤迁移：
> 1. 打开旧版，进入 **我的 → 配置包导出**，备份订阅配置
> 2. 卸载旧版
> 3. 安装 v0.9.8，然后导入刚才的备份
>
> 从 v0.9.8 开始签名固定，之后的版本都可以直接覆盖更新。

## ✨ 功能概览

| 功能 | 说明 |
| --- | --- |
| **分应用代理** | 内置 40 个国内常用应用（微信、支付宝、美团、网银、国服游戏等）黑名单，默认直连不绕代理 |
| **订阅覆写** | 自己的分流规则与 DNS 设置会合并进订阅，更新订阅时不会被覆盖 |
| **智能选路** | 支持并发拨号、自动挑选低延迟节点与 fake-ip 解析 |
| **一键测速** | 批量测试全部节点延迟，并自动切换到当前最快节点 |
| **桌面小组件** | 在桌面直接查看状态、一键开关；通知栏快捷开关同样可用 |
| **扫码导入** | 扫描二维码即可添加订阅，省去复制粘贴链接 |
| **节点收藏** | 常用节点可标星置顶，订阅更新后收藏仍然保留 |
| **局域网共享** | 手机开启代理，同一网络下的平板、电脑填入手机 IP 与端口即可共用 |
| **断网急救** | 网络异常时一键断开旧连接、清除 DNS 缓存并重启内核 |
| **双色主题** | 纯白与纯黑两套主题，切换时带过渡动画 |
| **动态头像** | 首页角色随作息变化，吃早餐、喝可乐、睡觉都有不同状态 |

## 🔐 文件校验

当前版本 **v0.9.8** 的 `lili-clash.apk`：

```text
SHA-256: d61641fa96dcdc0512759e20fc5c2f5c877467fd2b870cb0a40f8de727fcbefa
```

校验命令：

```bash
# Linux / macOS
sha256sum lili-clash.apk
```

```powershell
# Windows PowerShell
Get-FileHash .\lili-clash.apk -Algorithm SHA256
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

<div align="center">

**如果 LiliClash 对你有帮助，欢迎点个 ⭐ Star**

</div>
