# 随声提词

跟着你说话自动翻行的 macOS 口播提词器。普通话在本机识别，不上传，不录音。

A floating macOS teleprompter that follows your Mandarin speech, fully on-device.

![随声提词：读过的字变绿，停顿时稿子会等你](docs/screenshot.png)

匀速滚动的提词器，总和自己的节奏对不上：停下来想一想，它还在往前走；说快了，又得等它。随声提词听你读到哪里，就翻到哪里。你停顿，它就等着。说错了，点一下那一行就能接着读。

## 功能

- **语音跟随**：用系统自带的普通话听写，把识别结果和稿件逐字对齐。加字、改口、整句重读都能跟上，停顿时不会自己往前走。
- **匀速播放**：不想开麦克风时，可以切换成按字数匀速滚动，每分钟字数可调。
- **悬浮置顶**：窗口浮在其他应用和全屏应用上方，可以拖到摄像头正下方。⌘K 切换精简窗口。
- **好读的断行**：按标点和语气停顿断行，当前行高亮，读过的字变绿。播放时屏幕不会自动休眠。
- **自动提取正文**：Markdown 优先读取标题含「提词器」的小节，跳过拍摄提示、备注和表格。SRT、VTT 字幕会去掉序号和时间码。
- **AI 送稿**：附带一个 Agent 技能。在 Codex、Claude Code 等能运行本机命令的 AI 对话里说一句「送到提词器」，稿子就会出现在窗口里。
- **保护隐私**：音频只在内存中处理，不保存录音。暂停、最小化、隐藏或退出时关闭麦克风。

## 系统要求

- Apple Silicon 的 Mac，macOS 26 或更高版本。语音跟随用到了 macOS 26 新增的本机听写接口。
- 在「系统设置 → 键盘 → 听写」里添加普通话。没有听写模型时，仍可使用匀速播放。
- 从源码构建需要 Xcode 26 或带 macOS 26 SDK 的 Command Line Tools。

## 安装

### 下载

在 [Releases](https://github.com/hacksman/suisheng-teleprompter/releases) 下载最新的 zip，解压后把「随声提词.app」拖进「应用程序」。

App 使用本机临时签名，没有经过 Apple 公证，第一次打开会被系统拦下。看到无法验证开发者的提示后，打开「系统设置 → 隐私与安全性」，在页面下方点「仍要打开」。也可以在终端运行：

```sh
xattr -dr com.apple.quarantine /Applications/随声提词.app
```

### 从源码构建

```sh
git clone https://github.com/hacksman/suisheng-teleprompter.git
cd suisheng-teleprompter
./build.sh /Applications/随声提词.app
```

不带参数时输出到 `build/随声提词.app`。重新构建后签名会变，macOS 可能再次询问麦克风权限。

## 开始录制

1. 打开随声提词，把窗口拖到摄像头正下方。
2. 按空格开始。第一次使用时允许麦克风访问，看到「正在听」后开口。
3. 照着屏幕读。绿色是已经对上的字，白色是接下来要读的部分。
4. 录完按空格暂停。

提词器本身不录像，录制仍用原来的相机或录屏软件。录整个屏幕会把提词器也录进去，录电脑操作时建议只采集目标窗口。

普通话识别偶尔会慢半拍，专有名词多或跳过一大段时可能跟丢。点一下正在读的那一行、滚动或按 ↑ ↓ 都能重新定位，拖底部进度条可以跨段跳转。

| 快捷键 | 功能 |
|---|---|
| 空格 | 开始 / 暂停 |
| ↑ ↓ | 上一行 / 下一行 |
| Esc | 暂停，或退出精简窗口 |
| ⌘R | 回到开头 |
| ⌘K | 切换精简窗口 |
| ⌘E | 粘贴或编辑文稿 |
| ⌘O | 打开文稿或字幕 |
| ⌘= / ⌘- | 放大 / 缩小文字 |
| ⌃⇧空格 | 在其他应用里开始 / 暂停，默认关闭，可在设置里开启 |

空格和方向键在提词窗口处于前台时生效。字号、匀速播放的语速和背景透明度在右上角的设置里调整。

## 换稿

- **粘贴**：⌘E 打开编辑器，粘贴或修改后点「使用这篇稿」。稿件存为本机草稿，不改动原文件。
- **打开文件**：⌘O 打开 UTF-8 编码的 Markdown、TXT、SRT 或 VTT。
- **选题文件夹**：把稿件放进 `~/Documents/口播/选题/`，文件名里带「口播稿」，例如 `2026-12-14-新选题-口播稿.md`。点左上角的标题就能切换。启动时默认打开文件名排在最后的一篇，按日期命名时就是最新一篇。
- **命令行**：`open -a /Applications/随声提词.app 稿件.md`。正在播放或编辑时不会强行换稿。

Markdown 里有标题含「提词器」的小节时（例如 `## 口播稿（提词器版）`），只读这一节，读到下一个标题或 `**备注`、`**可删` 开头的段落为止。引用块、表格、图片和分隔线会被跳过，链接只保留文字。格式可以参考[示例稿件](Examples/第一次用随声提词-口播稿.md)。

## 让 AI 直接送稿

[`skills/send-to-teleprompter`](skills/send-to-teleprompter) 是一个 Agent 技能。把整个文件夹复制到 AI 工具的技能目录：

```sh
cp -R skills/send-to-teleprompter ~/.codex/skills/    # Codex
cp -R skills/send-to-teleprompter ~/.claude/skills/   # Claude Code
```

之后在能运行本机命令的 AI 对话里说：

- 「把刚才这版送到提词器。」
- 「把最新的字幕导入随声提词。」

技能会把稿件交给 App，等 App 回执确认标题和行数后才报告导入成功。正在播放或编辑时，它会提醒你先暂停，不会打断录制。

也可以直接运行脚本：

```sh
python3 skills/send-to-teleprompter/scripts/send.py --file 稿件.md
pbpaste | python3 skills/send-to-teleprompter/scripts/send.py --stdin --title "剪贴板里的稿"
```

`--latest-srt` 会从 `~/Documents/口播` 找最新的字幕，`--latest-script` 会从 `~/Documents/口播/选题` 找最新的口播稿。文件夹在别处时，用环境变量 `SUISHENG_HOME` 指定。

## 隐私

- 语音跟随使用 macOS 本机听写，音频只在内存中处理，不上传，不保存录音。
- 只在你按下开始后打开麦克风，暂停、最小化、隐藏或退出时关闭。
- 草稿和设置保存在本机的偏好设置里。App 本身没有任何联网代码。

## 开发

没有 Xcode 工程，全部源码直接用 `swiftc` 编译。

| 文件 | 作用 |
|---|---|
| `App.swift` | 启动、窗口、菜单和快捷键，接收外部打开的文件 |
| `Model.swift` | 播放状态、稿件来源、草稿和设置 |
| `Script.swift` | 正文提取、断行，以及把识别结果对齐到稿件的 `Follower` |
| `Voice.swift` | 麦克风和 macOS 26 的 `SpeechAnalyzer` 本机听写 |
| `Reader.swift` | 绘制提词正文 |
| `Interface.swift` | SwiftUI 界面 |
| `Shortcut.swift` | 可选的全局快捷键 |
| `Tools/Icon.swift` | 构建时生成 App 图标 |

运行不需要麦克风的测试：

```sh
./test.sh
```

用一段录音按原语速回放，检查跟读效果，不会打开麦克风：

```sh
swiftc Script.swift Voice.swift Tests/Stream.swift -o /tmp/suisheng-replay
/tmp/suisheng-replay 稿件.md 录音.wav
```

界面测试会打开一个窗口并模拟点击，截图存到 `SNAPSHOT_DIR`，默认是临时目录：

```sh
swiftc -D TEST_UI ./*.swift Tests/UI.swift -o /tmp/suisheng-ui
/tmp/suisheng-ui
```

送稿脚本通过 `open -a` 把稿件交给 App。App 收到 `suisheng-` 开头的临时目录里的文件后，把结果写进偏好设置里的 `cueReceipt`，脚本据此确认是否导入成功。

## 许可证

[MIT](LICENSE)
