# Codex 启动动画与管理器

在 Windows 上为 Codex 桌面版添加启动动画，并在 Codex 用量徽章旁提供切换和预览入口。本项目是社区适配，与 OpenAI 及各上游项目无官方隶属关系。

## 动画

| 动画 | 来源 | 仓库内内容 |
| --- | --- | --- |
| 初代龙动画 | [dragon-codex-boot](https://github.com/yushua0808-cpu/dragon-codex-boot) | 启动器源码；视频需自行提供 |
| 龙动画 4K | [codex-dragon-boot](https://github.com/Yukiookami/codex-dragon-boot) | 启动器源码；视频需自行提供 |
| Codex 光影动画 | [dsh-boot-suite](https://github.com/LeeRolling/dsh-boot-suite) | Codex 适配源码，使用合成音效与语音 |
| Codex Canvas 光场 | [dsh-startup-screen](https://github.com/QIFANAI/dsh-startup-screen) | Codex 适配源码与 Canvas 光场效果 |
| 86 启动 · 短版 / 长版 | [dsh-86-startup](https://github.com/JonathanChang-alt/dsh-86-startup) | 适配代码；安装时从上游源码读取动画、图像与语音 |

动画管理器基于 [Codex Usage Badge](https://github.com/jaykinhoo9/codex-usage-badge) 的 Windows 安装版运行：在新版 Codex 中，徽章和动画按钮显示在侧栏底部的账号右侧。点击播放图标可以启用或预览动画。前两种的预览播放原始视频，其余动画使用独立预览，预览不启动 Codex。

## 安装条件

- Windows 10/11 64 位，已安装并登录 Microsoft Store 版 Codex 桌面应用。
- 已安装 Windows 版 Codex Usage Badge 0.10.1，并知道安装目录（文件夹名为 `CodexUsageBadge`）。管理器依赖该版本的注入接口；其他版本可能不兼容。
- .NET Framework 4.8、Microsoft Edge WebView2 Runtime、Git，以及徽章所需的 Node.js 运行环境。
- [Microsoft.Web.WebView2 1.0.4314.35 NuGet 包](https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/1.0.4314.35)，下载为 `.nupkg` 文件。安装器从中提取 WebView2 所需文件。

## 安装

在 64 位 PowerShell 中执行，下列路径需要替换为你自己的路径。目标目录必须不存在，其父目录必须已经存在。

```powershell
git clone https://github.com/JonathanChang-alt/dsh-86-startup.git
git clone https://github.com/SereneFortune/codex-startup-animations.git
cd codex-startup-animations
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 `
  -Destination 'D:\Apps\codex-startup-animations' `
  -BadgeRoot 'C:\path\to\CodexUsageBadge' `
  -WebView2Package 'C:\path\to\Microsoft.Web.WebView2.1.0.4314.35.nupkg' `
  -Dsh86Source '..\dsh-86-startup'
```

安装器构建启动器，从本机 Codex 安装包提取透明图标，配置用量徽章管理入口，启用 Canvas 动画，并设置当前用户的动画监听器登录启动项。已有动画监听器时，安装器会拒绝覆盖；先自行停用或迁移已有安装。安装器修改指定徽章目录中的 `agent.cjs`，其失败回滚和版本检查见 `manager/Install-Manager.ps1`。

安装后重启用量徽章后台，使菜单注入生效：在 PowerShell 中将 `$badge` 改为实际徽章目录后执行：

```powershell
$badge = 'C:\path\to\CodexUsageBadge'
$env:LOCALAPPDATA = Split-Path -Parent $badge
. (Join-Path $badge 'manage-windows.ps1') -Action Functions
Initialize-Context
Stop-Worker
Start-Worker
```

为通过动画启动 Codex，可为安装目录的 `DragonCodexBoot.exe` 创建桌面快捷方式，或通过资源管理器将它固定到任务栏。原有的 Store 应用固定图标仍可能直接启动 Codex，需要按自己的习惯替换。已运行的 Codex 若没有徽章调试连接，需要先正常退出再启动；启动器不会强制结束它。

## 龙动画视频

由于上游媒体使用条款与代码许可证不同，本仓库不分发龙动画视频。请在具备相应使用权的前提下，从对应上游项目取得素材，并分别放到安装目录：

```text
dragon-codex-boot/media/startup.mp4
codex-dragon-boot/media/startup.mp4
```

素材就位后即可在菜单中切换或预览。86 动画的角色图像、标识和配音具有独立权利限制；安装器从用户自行克隆的上游项目复制资源，仅供符合上游说明的个人使用。Web 动画使用合成音效；其音轨与部分本机原版可能不同。Canvas 版本中不可从 Codex 获取的 DeepSeek 宿主自检字段显示为“—”。

## 命令行切换

也可以在安装目录运行：

```powershell
.\Switch-Animation.ps1 -Variant dsh-startup-screen
# 其他可选值：dsh-boot-suite、dragon-codex-boot、codex-dragon-boot、dsh-86-short、dsh-86-long
```

切换时会检查所选文件，并使用互斥锁和失败回滚；动画播放中需要等待结束。用量徽章自动更新可能覆盖底栏适配和菜单接入，可重新运行 `manager/Install-Manager.ps1` 并重启徽章后台。

## 许可与素材

各动画的上游代码许可证及第三方声明保留在对应 `animations/` 子目录。视频、第三方音频和品牌标识不因代码的 MIT 许可而获得额外授权。Codex/ChatGPT 商标归其权利人所有，安装器从用户本机已安装的 Codex 提取图标；仓库不分发该图标。请遵守各上游项目与素材的使用条款。

本仓库的跨机器全新安装尚未完成端到端验证；徽章注入接口、客户端包结构和官方图标资源可能随版本变化。