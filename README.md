# Windows 任务栏透明守护程序

这是一个针对 Windows 11、PowerToys Light Switch 与微信截图组合使用时，
任务栏可能从半透明变成强调色纯色的问题而编写的小型后台守护程序。

程序安装后会静默运行，不显示窗口，也不需要每次截图后手动修改设置。

## 问题现象

当前使用环境：

- Windows 11 24H2，内部版本 26100
- PowerToys Light Switch，用于自动切换明暗模式
- 微信 `Alt+A` 截图
- Wallpaper Engine 动态壁纸

Light Switch 切换到深色模式后，任务栏原本可以正常显示为半透明状态，
壁纸的颜色能够透过任务栏。

![微信截图前的半透明任务栏](images/before-wechat-screenshot.png)

但是，使用微信 `Alt+A` 打开截图界面并退出后，任务栏可能变成整条蓝色
强调色，而且不会自动恢复透明。

![微信截图后变成强调色的任务栏](images/broken-after-wechat-screenshot.png)

这不是 Wallpaper Engine 停止运行，也不是 Windows 的“透明效果”被关闭。

## 实测结果

在 PowerToys `0.98.1` 和更新后的 `0.100.0` 中均进行了复现测试。

测试流程：

1. 使用 Light Switch 切换到深色模式。
2. 确认任务栏处于半透明状态。
3. 按下微信截图快捷键 `Alt+A`。
4. 按 `Esc` 退出截图。
5. 对比截图前后的注册表状态和任务栏外观。

关键注册表位置：

```text
HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize
```

关键值：

```text
ColorPrevalence
```

实际观察结果：

| 阶段 | ColorPrevalence | 任务栏状态 |
| --- | ---: | --- |
| 微信截图前 | `0` | 半透明 |
| 微信截图中 | `0` | 截图遮罩状态 |
| 退出微信截图后 | `1` | 蓝色强调色 |

`ColorPrevalence=1` 对应 Windows 设置中的：

> 在开始菜单和任务栏上显示强调色

因此，微信截图退出时发生的主题状态变化或任务栏重绘，使这个值被重新设为
`1`，任务栏便显示为强调色。这里能够确认的是注册表值的变化时机；仅凭外部
测试无法进一步断定具体由微信、Light Switch 还是二者的兼容过程中的哪段
代码写入。

## 解决原理

`TaskbarTransparencyGuard.ps1` 会在后台监听上述注册表位置。

当 `ColorPrevalence` 被其他程序改成 `1` 时，守护程序会立即：

1. 将它重新设为 `0`。
2. 通知 Windows 刷新主题状态。
3. 在本地日志中记录一次纠正操作。

实测中，人工将该值改为 `1` 后，守护程序大约在 **50 毫秒**内恢复为
`0`。微信截图端到端测试也已通过，截图退出后任务栏继续保持半透明。

![安装守护程序后退出微信截图，任务栏仍保持透明](images/fixed-after-wechat-screenshot.png)

程序使用 Windows 原生的 `RegNotifyChangeKeyValue` 等待注册表变化，不是
持续高频轮询，因此空闲时几乎不占用 CPU。

## 当前使用方法

本机已经安装并启动，无需再次操作。

平时正常使用微信 `Alt+A` 截图即可。守护程序会：

- 在后台无窗口运行
- 登录 Windows 后自动启动
- 自动纠正任务栏强调色
- 防止重复运行多个实例

实际运行目录：

```text
C:\Users\15721\AppData\Local\TaskbarTransparencyGuard
```

开机启动快捷方式：

```text
%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\
Taskbar Transparency Guard.lnk
```

## 检查运行状态

在此项目目录打开 PowerShell，然后运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Status.ps1
```

正常状态示例：

```text
Installed       : True
StartupEnabled  : True
Running         : True
ColorPrevalence : 0
Healthy         : True
```

只要 `Healthy` 显示为 `True`，就表示文件、自启动、后台进程和任务栏设置
均处于正常状态。

## 重新安装或启动

如果守护程序没有运行，执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Install.ps1
```

安装脚本会：

1. 将最新版守护脚本复制到 `%LOCALAPPDATA%\TaskbarTransparencyGuard`。
2. 创建当前用户的登录自启动快捷方式。
3. 停止旧实例并启动新实例。
4. 检查后台进程是否成功保持运行。

整个过程不需要管理员权限。

## 停止并卸载

执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Uninstall.ps1
```

卸载脚本会停止后台进程，并删除运行文件和登录自启动快捷方式。

## 文件说明

| 文件 | 用途 |
| --- | --- |
| `TaskbarTransparencyGuard.ps1` | 注册表监听和自动恢复主程序 |
| `Install.ps1` | 安装、启动并设置登录自启 |
| `Status.ps1` | 查看安装和运行状态 |
| `Uninstall.ps1` | 停止并卸载程序 |
| `images/` | 问题复现与修复效果截图 |

## 日志与故障排查

运行日志位于：

```text
%LOCALAPPDATA%\TaskbarTransparencyGuard\guard.log
```

出现以下记录，表示程序成功拦截并恢复了一次设置：

```text
ColorPrevalence corrected to 0 after registry change.
```

如果 `Status.ps1` 显示 `Healthy : False`，可先重新运行 `Install.ps1`。

## 注意事项

- 本程序会始终关闭“在开始菜单和任务栏上显示强调色”。
- 如果你希望主动使用纯色强调色任务栏，需要先卸载或停止本程序。
- 本程序不会修改 Wallpaper Engine、微信或 PowerToys 的安装文件。
- 本程序只修改当前 Windows 用户的 `ColorPrevalence` 设置。
- PowerToys 或微信未来修复兼容问题后，可以直接运行 `Uninstall.ps1` 移除。
