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

GitHub 的 Windows x64 便携包附带官方 Node.js 可执行文件和完整上游许可。其余三个程序分别从本仓库的 `launcher/`、`settings/` 和 `voice/` 构建。源码与 DST 模组包不含 Node.js 或其他第三方可执行程序。以下清单区分了实际附带的组件和仅供另行构建的依赖。

**Node.js v24.24.0**　Copyright Node.js contributors. All rights reserved. 便携包原样保留 [Windows x64 发行包](https://nodejs.org/dist/v24.24.0/node-v24.24.0-win-x64.zip)的 `node.exe` 与完整 LICENSE。许可和内置组件声明位于 `Campfire/runtime/NODE-LICENSE.txt`，再次分发须一并保留。可核对[上游校验清单](https://nodejs.org/dist/v24.24.0/SHASUMS256.txt)、[对应源码及许可](https://github.com/nodejs/node/tree/v24.24.0)。本项目的 MIT 授权不替代任何上游许可。

| 类别 | 项目及用途 |
|---|---|
| 房主桥接 | Windows 便携包使用随附的 Node.js 24.24.0。自行开发可使用系统安装的 Node.js 24。 |
| 界面、本机保护及便携版语音 | 系统侧 .NET Framework、Windows 数据保护和 System.Speech。中文识别和朗读使用玩家系统已安装的组件，未分发微软音色数据。 |
| 可选美术构建 | sharp、Python、Pillow。已有编译后美术时无需安装。 |
| 可选神经语音构建 | sherpa-onnx、ONNX Runtime、SenseVoice、Kokoro、声线、词典和 eSpeak NG 数据。GitHub 便携包未包含这些文件，不同文件可能适用不同许可。 |
| 可选离线推理 | llama.cpp 及 CUDA 相关依赖、Qwen4-35B-A3B 的 UD-IQ4_XS GGUF 两分片。仓库中的下载脚本只提供下载方式与校验值。 |
| 外部服务 | 由房主选择和配置，数据政策、使用条款和收费由相应服务商决定。没有附赠密钥或额度。 |

Lite、Text（含 Node.js）和 Host 是另行构建的本地版本。制作这些版本的脚本不代表已获得其所有组成部分的再分发许可。
