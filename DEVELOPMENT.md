# 篝火计划开发与验证

## 最小启动

源码版不含运行时、付费凭据或语言模型。可先用 Windows x64 与 Node.js 24 运行文字桥接。开发测试使用过 Node.js 24.24.0。程序使用内置 SQLite 和标准库，不需要安装 JavaScript 运行依赖。

1. 用 PowerShell 运行 `.\settings\build.ps1` 生成独立的模型设置程序。构建使用 Windows 的 .NET Framework 4.x 编译器。
2. 启动自己部署的兼容模型服务，或者准备自己的 API 配置。运行 `node start.mjs --settings`，按 [模型设置](MODEL.md) 配置。也可以手写配置，跳过图形设置构建。
3. 从源码根目录使用 `.\install.ps1` 安装模组。找不到游戏时把路径换成自己的游戏安装位置，例如 `.\install.ps1 -Game "D:\SteamLibrary\steamapps\common\Don't Starve Together"`。已有未由篝火管理的同名目录会停止安装以保护原文件。
4. 运行 `node start.mjs --no-panel`，在游戏内输入 `/cf both` 邀请同伴。连接外部服务时不需要下载随包模型。

如果系统限制运行 PowerShell 脚本，可以改用 Windows 便携包内已构建的设置窗口，或按[手动配置说明](MODEL.md)准备本机配置。手动安装模组时，先退出游戏，将同版本 DST 包里的 `campfire_local` 文件夹放在游戏的 `mods` 下。也可以把仓库的 `mod` 文件夹复制到 `mods`，改名为 `campfire_local` 并把仓库根目录的 `LICENSE` 和 `THIRD_PARTY.md` 一起复制进去。检查 `mods/campfire_local/modinfo.lua` 直接存在，避免多套一层目录。若已有同名目录请先备份。手动安装的目录继续用手动方式更新。

直接运行 `node start.mjs --practice --no-panel` 可在没有模型时体验基础委托和建家。试玩模式不连接模型服务。普通启动时显式选择的模型负责决策，不会自动退回试玩。

便携版面板执行 `.\voice\build.ps1 -SystemSpeech`，使用 Windows .NET Framework 与系统提供的桌面简体中文语音组件。若需要另行构建神经语音版，则用 `.\voice\build.ps1`，在 `runtime` 配置相互兼容的 sherpa-onnx 托管和原生 DLL、ONNX Runtime，以及 `kokoro`、`sensevoice` 目录。两个面板都存在时优先使用神经语音版。没有语音依赖也能运行文字模式与独立的模型设置程序。

离线模式复用 `runtime/llama` 中的推理程序和 `runtime/models` 中的指定 GGUF 分片。仅在确实需要时使用 `download.mjs`，它会从外部下载约 32 GB 的模型权重，不包含推理引擎。默认的加载参数面向开发机，其他显卡可以选择经验证适合本机的模型服务。

## 代码入口

| 文件 | 用途 |
|---|---|
| `start.mjs` | 决定启动方式、服务生命周期和原有离线进程管理 |
| `launcher/` | 查找 Steam 游戏目录、校验安装、保留旧版并管理桥接进程 |
| `practice.mjs` | 仅在明确选择规则试玩时，从游戏允许的动作中选下一步 |
| `model-config.mjs`、`model-settings.mjs`、`settings/` | 校验地址与授权范围，管理 Windows 用户密钥与设置窗口 |
| `model-client.mjs` | 生成兼容请求、能力检测、输出校验与错误分类 |
| `model-usage.mjs`、`model-context.mjs` | 每日计数、可选远程上下文和省费判断 |
| `bridge.mjs`、`orders.mjs`、`player.mjs` | 接收游戏状态、理解委托、限制合法动作并处理对话 |
| `mod/scripts/campfire_party.lua` | 游戏内角色与任务生命周期，断线时保留待处理委托 |

新增服务预设时，只在 `model-config.mjs` 定义默认地址和协议选项。仅在相应预设上附带供应商特有参数。需要新协议时单独实现转换并复用校验、取消、计量和隐私规则。不要从游戏消息、模型回答或对话文本读取 API 地址或密钥。

## 可重复的检查

在项目根目录运行。接口单元测试、设置窗口检查和 HTTPS 场景均不连接付费服务。

```powershell
node --no-warnings --test validation/*.test.mjs
node --no-warnings validation/settings.mjs
node --no-warnings validation/host-roundtrip.mjs
```

- 设置窗口检查需先构建 `CampfireModels.exe`。加 `--preview` 可在本机生成使用合成配置的排版图。
- HTTPS 场景需要 PowerShell 7.4+ 和空闲的本机 17846 端口。只为临时子进程信任一次性本机证书，不改变系统信任库。测试目录独立，进程退出后清理。
- 便携版面板用 `node --no-warnings validation/panel.mjs --windows-voice`。神经语音构建去掉最后一个参数即可。测试不录音也不播放。
- 断网恢复演练使用 `node --no-warnings validation/linkloss.mjs`。需要游戏的独立服程序、同步后的模组和空闲的 QA 端口。先设置 `DST_ROOT` 指向实验用游戏目录。测试服用独立存储，不读取玩家世界。
- 其他 `validation/field.mjs` 专项也需要独立游戏环境。仅限本机模型实测时设置 `CAMPFIRE_QA=1` 并启动隔离桥接服务。默认隔离模式不读正式模型配置。需要测试已有服务时，使用 `node start.mjs --qa-local 本机测试配置.json --no-panel`，只允许无密钥回环地址。

## 美术资源复现

日常启动已有全部角色资源。仅需重绘或核对素材时，在单独的一份源码副本中准备 sharp 和 Pillow。复现用过 Node.js 24.24.0、sharp 0.35.6、Python 3.12.16 和 Pillow 13.0.0。以下命令会更新副本中的人物、图标和动画。第一步将部件写入 `runtime/illustrations`，第二步生成模组使用的图集和动画。界面示例图来自独立的合成界面检查。

```powershell
node art/characters.cjs
python art/export.py
python art/cover.py
```

第三步复用角色部件生成仓库封面。默认使用 Windows 系统的微软雅黑粗体，可通过 `CAMPFIRE_FONT` 指定其他有使用权的中文字体。压缩包的创建时间会变化。核对动画时，比较每个 ZIP 中的 `build.bin`、`anim.bin`、`atlas-0.tex` 内容。

## 分发前

在干净源码根目录按顺序运行以下命令。最后一条刷新同版本压缩包的 SHA-256 清单。请勿混用已有的私人打包目录。

```powershell
.\launcher\prepare-node.ps1
.\settings\build.ps1
.\voice\build.ps1 -SystemSpeech
.\launcher\build.ps1
.\validation\launcher.ps1
.\package.ps1
.\package-host.ps1 -Edition Source
.\package-host.ps1 -Edition Portable
```

- `DST` 只含游戏模组和两份许可说明。`Source` 从明确的文件清单构建，包含源码、测试和资源。GitHub 也会从版本标签生成源码下载。
- `Portable` 生成常用的 Windows x64 便携包。解压后第一层只有 `Campfire.exe` 和 `Campfire/`。准备脚本只从 Node.js 官方下载指定 Windows ZIP，逐一校验压缩包、运行程序和许可证。构建启动器后若更改模组或许可，需再编译一次启动器以刷新内嵌的文件清单。
- 要验证解压后的桥接服务，请把全新的便携 ZIP 解压到仓库的 `runtime/qa-portable/`，再运行 `node --no-warnings validation/portable.mjs runtime/qa-portable`。使用空闲的 17846 端口和本机模拟接口，会写入独立测试配置。请不要使用正在游玩的副本。
- `TextNodeRequired` 可另行构建。玩家自备系统 Node.js 24，不附加语音、推理引擎、模型或第三方二进制组件。
- `Text`、`Lite`、`Offline` 另需对应的运行时和模型文件。分发这些构建前，须分别核对其第三方授权条件。
- 命令只打包清单列出的文件。新增文件时检查 `release-files.json` 及 [素材与第三方说明](THIRD_PARTY.md)。不上传整个开发目录、私人世界、对话、API 配置、录音、测试日志或运行时缓存。
