# JuniorKeys

适用于联想 Y700 五代 macOS 桌面的触屏键盘。当前快照为 1.8（构建 18），标签为 `v1.8-build.18`。

支持九宫格拼音、26 键、悬浮定位和手动呼出。按住右下角录音，松手后在本机识别，预览文字可编辑。菜单中可关闭语音输入。跨应用输入需要无障碍权限，语音输入需要麦克风权限。

## 来源

键盘布局、绘制、拼音及相关头文件基于 [juniorWee/y700-gen5-macos 的 BaldurDesktop/osk](https://github.com/juniorWee/y700-gen5-macos/tree/c611a5a80d7404bf321124f93709c3305b3fd77b/src/UniXNU-baldur/package/BaldurDesktop/osk)。链接指向核对源码时的参考提交。JuniorKeys 单独实现桌面应用入口、自动弹出和悬浮按钮，调整键盘位置与触摸处理，集成离线语音输入。

上游版权和第三方声明见 [LICENSE](LICENSE)、[THIRD_PARTY.md](THIRD_PARTY.md) 和 [附带许可](packaging/licenses)。语音识别使用 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 和 [SenseVoice](https://github.com/FunAudioLLM/SenseVoice)。

## 构建

在装有 Xcode 命令行工具的 macOS 上，从仓库根目录运行。准备脚本下载并校验 sherpa-onnx 1.12.23 静态库和 2024-07-17 版 SenseVoice int8 模型，复用已解压的本地依赖。

```sh
zsh packaging/prepare.zsh
zsh work/build-junior.zsh
```

输出位于 `work/v18/JuniorKeys.app`。构建脚本最后调用 `work/sign-junior.zsh`，使用原开发机钥匙串里的本地签名身份。仓库不含任何签名私钥。其他机器可在独立检出目录中把构建脚本的最后一行换成 `codesign --force --sign - "$app"` 进行临时签名。更换签名后 macOS 可能需要重新授权。

源码在 `work/osk/`。位置切换、语音控制、离线识别测试分别见 `work/PositionTest.m`、`work/VoiceControls.m` 和 `work/VoiceTest.m`。此仓库仅包含桌面应用，不涉及 ESP 刷写。
