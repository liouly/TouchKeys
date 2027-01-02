# <img src="packaging/TouchKeys.svg" width="48" alt=""> TouchKeys 指间键盘

[简体中文](README.md) · **English** · [1.10.0 release notes](https://github.com/liouly/TouchKeys/releases/tag/v1.10.0)

TouchKeys is an on-screen keyboard for touchscreen Macs and tablets running macOS. Dictate a paragraph offline, fix a name with Pinyin or English keys, then insert the draft into the field you were using. The app appears as **指间键盘** in Finder. This guide pairs the Chinese menu labels with their English meanings.

**[Download TouchKeys 1.10.0 for macOS (DMG)](https://github.com/liouly/TouchKeys/releases/download/v1.10.0/TouchKeys-1.10.0-macOS-arm64-offline.dmg)** · [ZIP archive](https://github.com/liouly/TouchKeys/releases/download/v1.10.0/TouchKeys-1.10.0-macOS-arm64-offline.zip) · ARM64 · macOS 26.0 or later · Both include the offline speech model.

## What's new in 1.10.0

- **Compact dictation.** Hold one large microphone button, review the transcript in a chat bubble, then tap a word to edit it. Switch layouts without losing your draft.
- **Optional text correction.** Connect your own model provider, fetch its model list and choose a reasoning effort. Recent context, preferred spellings and learning from manual edits are separate controls.
- **System input sources.** Use the current macOS input source on the full keyboard. A dedicated number row appears below the toolbar. Nine-key Pinyin keeps its own candidates.
- **Touch controls.** Hold Backspace to delete continuously. Drag the gray launcher to any edge and it retracts after three seconds.

## Install and try it

1. Quit any running copy before upgrading. Open the DMG and drag **指间键盘.app** to the Applications folder next to it. Once copying finishes, eject the disk image and launch **指间键盘** from Applications. If you downloaded the ZIP, extract it and move the app to Applications.
2. Open **试打窗口** (typing test) from the keyboard icon in the menu bar. Pick **九宫格** (nine keys), tap **6 4 4 2 6**, then tap **你好** in the candidate strip. This window works without cross-app permission.
3. For other apps, select **跨应用输入权限…** and enable the keyboard in System Settings → Privacy & Security → Accessibility. Wait for **已允许跨应用输入** in the test window. macOS may still list the older app name.
4. Tap a text field. **点输入框自动弹出** (show automatically) is on by default. To open the keyboard manually, turn that setting off, place the cursor and tap the expanded launcher or choose **显示键盘** (show keyboard).

The app is locally signed and has not been notarized by Apple. macOS may warn that it cannot verify the developer. Microphone access is requested when you first use dictation.

## Choose a keyboard

Tap the keyboard icon near the top right of a typing layout. Select **单键语音** (compact dictation), **九宫格拼音** (nine-key Pinyin) or **半屏全键盘** (full keyboard). You can also use the menu bar. The last layout is remembered.

![Keyboard layout picker](docs/keyboard-chooser.png)

| Nine-key Pinyin | Full keyboard |
| --- | --- |
| ![Nine-key Pinyin with candidates](docs/nine.png) | ![Full keyboard with editing toolbar and dictation](docs/full.png) |
| Pick a syllable on the left or expand the candidates with the arrow. Tap **123** for numbers. | Use the toolbar for arrows, copy and paste. Hold Space and slide to move the cursor. |

**Built-in Pinyin is the default.** On the full keyboard, look for **拼** on Space. If you see **A**, tap the globe to switch from English. Type `nihao`, then pick **你好** or press Space for the first candidate. Return inserts the raw spelling. The two Pinyin layouts share local learning data in `~/Library/Application Support/JuniorKeys`.

**跟随系统输入法** (follow the system input source) is off by default. Enable it in the menu bar or hold the globe to open the layout menu. In **系统 26 键**, Space shows the current input source. Tap the globe to send Control-Space, or select an input source from macOS. Candidate selection, learning and data handling depend on that input method. Finish composing before changing modes.

With this option on, only the full keyboard adds a **1 2 3 4 5 6 7 8 9 0** row under the toolbar. Nine-key Pinyin and the compact voice editor keep their built-in behavior. Fixed English remains available.

## Dictate and edit

**Hold the microphone and wait for the red recording indicator.** Release to finish. Long recordings are split near pauses after about 20 seconds of audio, then combined. Keep the original field focused. Switching apps cancels the session.

![Compact dictation with a toolbar, editable bubble, microphone and Return](docs/single-voice.png)

Compact dictation opens at its smallest size. Drag a lower corner to resize. Scroll the bubble to read a long draft. Tap text to open the editor, drag horizontally to select a phrase, then tap **完成** (done) to collapse the keys. Hold the microphone again to replace the draft. Closing the keyboard discards it.

Copy takes the selection or the whole draft. Paste, arrows and Backspace operate on the draft while it is open. With no draft, they act on the focused app. Editing is paused during recording and recognition.

| Record on a typing layout | Review before inserting |
| --- | --- |
| ![Recording indicator](docs/record.png) | ![Selecting a time in the transcript](docs/draft.png) |

Tap **填入** (insert) or Return to insert the displayed draft. A later Return is handled by the target app and may send the message. Hold Backspace for about 0.4 seconds to start repeating. Deletion speeds up until you lift or slide off the key. Emptying a draft stops the repeat before it reaches the target field.

SenseVoice processes audio locally in memory. TouchKeys does not upload audio or save recording files. Turn off **语音输入** (voice input) to hide the voice controls and stop audio prewarming. Secure input disables dictation. Finish any open Pinyin composition before recording.

## Optional model correction

Offline recognition works without an account or API key. Correction is off by default. When enabled, your provider receives the completed transcript and any enabled references. It may retain text or charge for requests.

1. Open **大模型设置…** (model settings). Select Responses or Chat Completions and enter your own service URL and API key. You can use a base such as `https://example.com/v1` or the full protocol endpoint. Prefer HTTPS. HTTP transmits the key and text in cleartext.
2. Choose **获取模型** (fetch models) or enter a model ID. The list request uses `/models` and contains no transcript. Pick a supported **推理强度** (reasoning effort), or leave the provider default to omit that parameter.
3. **测试连接** (test connection) sends a fixed sample and reports response time. Enable correction and choose **保存** (save).

You can insert the original immediately. Tap the correction status or start editing to stop waiting. A request already sent cannot be recalled. Switch between **原文** (original) and **改稿** (revision) to compare them. If the service fails or times out, the original stays available. The timeout starts at about three seconds for short requests and can reach 30 seconds for longer text or higher reasoning effort.

The key is stored in plaintext at `~/Library/Application Support/TouchKeys/model-key.json` with file permissions `0600`. Programs running as your user may read it. A saved key is reused only for the matching address. If your previous build used Keychain, enter your key once in Settings. TouchKeys leaves that old entry untouched.

### Memory and vocabulary

Open **记忆与词库** (memory and vocabulary). All three options start off.

- **Context** can include the last three confirmed voice drafts from the same app and field within ten minutes, up to roughly 240 trailing characters each. The app records what you insert through TouchKeys without reading the field contents. Unidentified fields get no context. An app that reuses a field across conversations may also reuse context. Clear it manually or quit to erase it.
- **Vocabulary** stores up to 256 local entries across apps. Enter a preferred spelling or a pair such as `Touch Kiss → TouchKeys` on each line. Only matching entries are sent, up to eight per request in list order. English matching ignores spaces and case. Context may independently contain names.
- **Learning** requires vocabulary. A manual correction followed by insertion can teach one short replacement. Simply accepting the model output, canceling or recording again adds no entry. Manual entries take priority. Edit or delete entries and save to update the list.

## Position and compatibility

Drag the lower handle to move a floating keyboard. Drag the gray launcher to any screen edge. After three idle seconds a translucent sliver remains. Tap it to expand, then tap again to show the keyboard. Toggle **显示悬浮球** to hide the launcher.

Tested on the fifth-generation Lenovo Y700. Other touch drivers need to deliver pointer events. Direct touch recording and haptics require compatible drivers. Automatic display depends on the target app's Accessibility support. Built-in Pinyin uses macOS `libmecabra`, which may vary by OS version. The keyboard runs after login.

## Build from source

Install the Xcode Command Line Tools and run from the repository root.

```sh
zsh packaging/prepare.zsh
zsh work/build-junior.zsh
```

The preparation script downloads and verifies sherpa-onnx 1.12.23 and the 2024-07-17 SenseVoice int8 model unless already unpacked. The result is `work/v19/指间键盘.app`. The last step uses the maintainer's local signing identity. For a personal test build in a separate checkout, replace the last line of `work/build-junior.zsh` with `codesign --force --sign - "$app"`. A signature change may require new permissions.

Keyboard code is based on [BaldurDesktop/osk](https://github.com/juniorWee/y700-gen5-macos/tree/c611a5a80d7404bf321124f93709c3305b3fd77b/src/UniXNU-baldur/package/BaldurDesktop/osk). [SystemKeys.h](work/osk/SystemKeys.h) follows the [Y700 keyboard driver example](https://github.com/MiaM1ku/Y700-5th-Gen-macOS/blob/b7792417f82f41f94c957ac990560af18bdc28cb/tools/baldur-osk/baldur-osk.m#L191) and falls back to macOS keyboard events. Speech uses [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) and [SenseVoice](https://github.com/FunAudioLLM/SenseVoice). See [LICENSE](LICENSE), [third-party credits](THIRD_PARTY.md) and [bundled licenses](packaging/licenses).
