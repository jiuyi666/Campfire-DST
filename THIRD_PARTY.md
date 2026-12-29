# 篝火计划的代码、素材和第三方组件

## 自有代码

Copyright (c) 2026 Campfire

本项目自有的程序代码、构建脚本和测试代码采用 [MIT 许可证](LICENSE)。复制、修改或分发时，请保留完整版权与许可声明。下文的美术说明只适用于素材，不改变 MIT 对代码授予的权利。

## 角色与界面素材

**署名为 Campfire（篝火计划）。** 对 Campfire 有权授权的自制素材，允许在篝火计划及其免费修改版中使用并随项目分享。分享时须保留上述署名和这份说明。不得单独销售这些素材。其他用途请另外取得权利人许可。

这些素材包括小满与林野的角色形象、头像、动画、图标、预览图和界面示例图。对应仓库中的 `art/*.png`、`art/*.ico`、`mod/anim/`、`mod/images/` 和 `mod/modicon.*`。单独的模组包中，后三类路径相对于 `campfire_local/`。绘图与导出脚本的程序逻辑适用 MIT，脚本中承载的角色图案以及导出的美术作品适用本节。

## 《饥荒联机版》

本项目由玩家独立开发，免费分享，与 Klei Entertainment 无官方隶属关系。游戏名称、品牌、原作内容及相关权利属于各自的权利人。游戏本体和独立服务器请自行取得。MIT 只授予项目权利人持有的代码权利，不构成 Klei 对商业化游戏模组或其他玩家创作的授权。

请查阅 Klei 的[模组与用户生成内容规则](https://support.klei.com/hc/en-us/articles/27787028069012-General-Mod-and-UGC-Guidelines)和[玩家创作规则](https://support.klei.com/hc/en-us/articles/360029880791-Player-Creation-Guidelines)。包括保持模组免费、代码可审阅、标明非官方来源及对外部素材取得许可并列明授权链接等要求。

## 运行及构建依赖

本次 GitHub 首发的源码、Text-NodeRequired 和 DST 包均不随附下表中的第三方程序、库或模型。文字包中的 `CampfireModels.exe` 由仓库的 `settings/` 源码在 Windows 上构建。自行构建其他版本并再次分发前，请针对实际版本逐一核对授权、声明文件、源码提供义务和下载来源。

| 类别 | 项目及用途 |
|---|---|
| 文字桥接 | Node.js 24，系统侧安装。Node.js 与内置组件各自保留上游许可。 |
| 设置界面和本机保护 | Windows .NET Framework、Windows 系统数据保护。使用操作系统提供的组件。 |
| 可选美术构建 | sharp、Python、Pillow。已有编译后美术时无需安装。 |
| 可选语音 | sherpa-onnx、ONNX Runtime、SenseVoice、Kokoro、声线、词典和 eSpeak NG 数据。不同文件可能适用不同许可。 |
| 可选离线推理 | llama.cpp 及 CUDA 相关依赖、Qwen4-35B-A3B 的 UD-IQ4_XS GGUF 两分片。仓库中的下载脚本只提供下载方式与校验值。 |
| 外部服务 | 由房主选择和配置，数据政策、使用条款和收费由相应服务商决定。没有附赠密钥或额度。 |

Lite、Text（含 Node.js）和 Host 是另行构建的本地版本。制作这些版本的脚本不代表已获得其所有组成部分的再分发许可。
