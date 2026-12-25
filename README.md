# TouchBeat

macOS Touch Bar 音乐拾音灯：抓取系统声音或麦克风，实时驱动 Touch Bar 全宽频谱波形，低音鼓点一亮就闪，图标随节奏跳动。

![TouchBeat icon](assets/AppIcon-1024.png)

## 安装

- 系统要求：macOS 14.2 或更高，带 Touch Bar 的 MacBook Pro（当前为 Apple Silicon 构建）。
- 下载：在 Releases 里取 `TouchBeat-0.1-macOS-arm64.zip`，解压后把 `TouchBeat.app` 拖到「应用程序」。
- 当前为 ad-hoc 签名、未公证，首次打开可能需要在「系统设置 → 隐私与安全性」里允许；系统音频与麦克风权限首次使用时分别授权。
- 也可以直接从源码构建，见下文「重建」。

## 说明

TouchBeat 是本地运行的 Swift / AppKit 菜单栏应用。系统声音使用 Core Audio 的非静音私有进程 Tap；麦克风通过 AVAudioEngine 采集；使用 Accelerate 做频域计算。应用不上传、保存原始音频，也不更改系统默认音频输入或输出设备。

Touch Bar 右侧的常驻栏（Control Strip，音量／亮度滑块那一排）里常驻一个频谱图标按钮，和菜单栏用同一套自绘图标（18×15 pt，不是电源符号）：造型照系统实时活动的 6 柱小波形，静态（关闭拾音）时按系统自带静态效果显示对称钟形 0.33 / 0.67 / 1.0 / 1.0 / 0.67 / 0.33；开启后每柱按所在频段能量在基准的 0.30～1.0 倍之间大幅起伏，并叠加鼓点脉冲到左侧三柱；点一下关闭拾音并收回全宽灯带，图标变暗灰的静态钟形；再点一下重新打开灯带，图标恢复白色并继续跳动。它使用未公开的 `addSystemTrayItem:` 与 `DFRElementSetControlStripPresenceForIdentifier` 接口，菜单里可用「常驻栏显示开关按钮」开启或移除。全宽灯带左侧的系统关闭叉号已隐藏（调用 DFRFoundation 的 `DFRSystemModalShowsCloseBoxWhenFrontMost(false)`，收起灯带时恢复），关灯请用常驻栏频谱按钮或菜单「开启拾音灯」。若因系统原因叉号仍出现并被点掉，应用会自动同步为关闭状态并把图标调暗，之后点常驻栏图标或菜单里的「开启拾音灯」都能重新打开。菜单栏图标也会随开关同步变暗或恢复。

菜单第一项「灯带样式」是显示形态总入口，分「全波形模式」和「跑马灯模式」两种：全波形为默认，左低频右高频；跑马灯模式下可在「跑马灯配色」里选连续彩虹、水波、火焰、极光、暮色及柔和纯色，直接点配色也会切回跑马灯。另可切换「全宽模式（覆盖控制区）」；节拍检测提供「动态鼓点」和「低频鼓点（原版）」。系统音频及麦克风首次使用时需要分别允许 macOS 权限。

## 全波形显示

默认的「全波形」不是从左到右推进的跑马灯，而是全宽居中对称的细圆角竖条，参考音乐播放器的动态波形：

- 从左到右对应 40 Hz 到 12 kHz 的 32 个对数频段，竖条在中间上下对称伸缩。
- 左侧低频段用更快的响应系数，鼓点一响立刻闪起、迅速回落，并叠加低频鼓点冲击。
- 右侧高频段放大动态幅度，变化更明显。
- 「波形条数」可调节竖条密度（默认 40 根，范围 20–60 根）。
- 「波形配色」提供霓虹七彩（默认，RGB 全色相从左到右展开）、赛博青粉、冰川蓝、熔金落日、糖果粉紫、冷白极简、青柠绿 7 种。

## 重建

需要 macOS 14.2 或更高、与当前系统 SDK 匹配的 Apple Swift 命令行工具。运行 `./build.sh`，输出 `build/TouchBeat.app`。`Package.swift` 是 Swift 工程定义，`Tests/` 保存基础信号、150 BPM 合成脉冲、动态响度、鼓点与人声样谐波对照以及 150 BPM 强中频背景下多频率鼓点测试，运行 `./test.sh` 可重新执行。当前构建使用本机 ad-hoc 签名，没有 Apple 开发者签名或公证；换机器、重新构建或重签后可能触发 Gatekeeper，或者需要重新授权系统音频及麦克风。

## 已知限制与验证状态

- 全局常驻使用未公开的 AppKit 接口，未来系统兼容性没有保证。当前设备上的全宽静态彩虹已由用户确认；全宽模式与原生栏切换、恢复已由用户确认；其他机型未验证。常驻栏频谱按钮使用未公开的 `NSTouchBarItem.addSystemTrayItem:` 和 DFRFoundation 的 `DFRElementSetControlStripPresenceForIdentifier`，不保证未来系统可用；系统升级后若按钮消失可在菜单取消勾选「常驻栏显示开关按钮」避免重复挂载。
- 灯带根据系统 Touch Bar 视图当前分配的宽度调整；全宽布局依赖非公开的系统视图层级和接口，其他机型及未来系统版本未验证。
- 系统音频与内置麦克风在当前 Mac 上均曾确认收到真实信号，用户确认暂停音乐后灯带熄灭。环境噪声门限需要按现场调节，数值不等同于声压级 dB SPL。
- 动态鼓点已改为 40–160 Hz 低频带自身相对慢基线的起振检测，中高频只做占比门控，不再作为触发条件。6 套合成信号测试与 5 组多编曲场景（满编舞曲、人声主导、重低音、半拍鼓、纯人声）回归通过：鼓点命中 50/50，平均检测延迟 6.8 ms，纯人声 0 误触发。持续低音每拍重新起音的半拍鼓场景仍会偶发误触发，仍需用真实音乐验收。合成信号测试不能代替真实音乐和蓝牙耳机验收。
- 外接输入设备、蓝牙耳机、Touch ID/系统安全界面、登录自启动、异常退出恢复和长时间电池表现尚未完成验证。保持屏幕常亮会阻止整个显示器休眠，不只影响 Touch Bar。
- 目前为 Apple Silicon 构建。此开发预览版未完成全部产品验收。

## 参考资料

独立编写，没有复制参考项目代码。Touch Bar Visualizer 为 AGPL-3.0，touch-baer 为 MIT；阅读各项目时应遵守其协议。

- https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps
- https://github.com/supersimple33/Touch-Bar-Visualizer
- https://github.com/Toxblh/MTMR
- https://github.com/a2/touch-baer

## 品牌标识

应用图标采用极简方案：黑色圆角方块、6 根白色钟形波柱，顶部中央一枚绿色节拍点（#3BE477）。源文件见 `assets/AppIcon.svg`，1024 位图为 `assets/AppIcon-1024.png`，打包时由 `TouchBeat.app/Contents/Resources/AppIcon.icns` 提供。
