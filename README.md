# Snw-Ps2Exe-Bulilder
Modern WPF GUI for converting PowerShell scripts (.ps1) to standalone executables (.exe) using [PS2EXE](https://github.com/MScholtes/PS2EXE). Dual themes, x86/x64/Both builds, embedded files, live command preview. Single-file deployment, no install required. Built for speed, clarity, and zero installation — just run one `.ps1` file.


![Version](https://img.shields.io/badge/version-0.01-blue)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue)
![Platform](https://img.shields.io/badge/platform-Windows-lightgrey)
![License](https://img.shields.io/badge/license-MIT-green)
![PS2EXE](https://img.shields.io/badge/PS2EXE-required-orange)


---

## ✨ Features

- **🎨 Dual themes** — Light & Dark, Dark by default
- **🎯 x86 / x64 / Auto / Both** — build one or two executables
- **📦 Embed files** — pack JSON, PNG, DLL resources into the EXE
- **🖋 Custom metadata** — Title, Description, Company, Product, Version
- **🎭 Custom icon** — attach your own `.ico`
- **🔒 Security options** — No Console, Require Admin, STA mode
- **👁 Live command preview** — see the exact `Invoke-PS2EXE` call
- **🛡 PS2EXE auto-detection** — install it with one click
- **⚠ Overwrite protection** — confirm before replacing existing files
- **🔄 Cancel-safe** — abort long builds cleanly
- **📁 Auto-open folder** after successful build
- **🧹 Zero install** — no admin rights, no dependencies

---

## 🚀 Quick Start

### Prerequisites

| Requirement | Version | Notes |
|-------------|---------|-------|
| Windows     | 10 / 11 | PowerShell 7+ also supported |
| PowerShell  | 5.1+    | Or PowerShell Core 7+ |
| PS2EXE      | Latest  | Auto-installed on first build |
| Internet    | Optional | Required only for PS2EXE install |

### Run

```powershell
# Download SNW-PS2EXE-Builder.ps1 and run:
powershell -ExecutionPolicy Bypass -File "PS2EXE_Builder.ps1"
```

That's it. The app opens, detects PS2EXE, and you're ready to build.

---

## 📖 Usage

### Basic workflow

1. **Select a script** — click `Browse` next to "Script (.ps1)"
2. **Choose output** — auto-filled to `<script>.exe`
3. **Set metadata** — Title, Description, Company, Product, Version (optional)
4. **Pick architecture**:
   - **Auto** — let PS2EXE decide (recommended for scripts)
   - **x86** — 32-bit build
   - **x64** — 64-bit build
   - **Both** — produces `app_x86.exe` + `app_x64.exe`
5. **Configure options**:
   - `No Console` — required for GUI scripts (WPF/WinForms)
   - `Require Admin` — triggers UAC prompt on run
   - `STA Mode` — required for WPF/WinForms (most UI scripts)
   - `Embed Files` — pack resources into the EXE
6. **Click `Build EXE`** — done!

### Building SnwOllamaChat as an example

- Script: `SnwOllamaChatGUI.ps1`[SnwOllamaChatGUI.ps1](https://github.com/AmeenSnw/SnwOllamaChat/blob/main/SnwOllamaChatGUI.ps1)
- No Console: ✅
- STA Mode: ✅
- Architecture: Both (for max compatibility)
- Icon: `snw.ico`
- Result: `SnwOllamaChat_x86.exe` + `SnwOllamaChat_x64.exe`

---

## ⚠ Important Limitations

### What PS2EXE can and cannot do

| Capability | Support |
|------------|---------|
| Convert `.ps1` to `.exe` | ✅ |
| Embed data files (JSON, PNG, DLL) | ✅ via `-embedFiles` |
| Bundle other `.ps1` scripts | ❌ **Not supported** |
| Set custom icon | ✅ |
| Set version metadata | ✅ |
| Hide console window | ✅ |
| Require admin | ✅ |
| Sign executable | ❌ (do externally) |

### Bundling other `.ps1` files

If your script calls `.\helper.ps1`, PS2EXE will **not** include it. You have
two options:

1. **Dot-source it** inside the main script:
   ```powershell
   . "$PSScriptRoot\helper.ps1"
   ```
2. **Inline it** directly into the main script

### Antivirus false positives

Some AV engines flag PS2EXE output. Solutions:
- Sign the EXE with a code-signing certificate
- Submit false positive to Microsoft
- Add folder to Defender exclusions for personal use

### Encoding requirements

Scripts **must** be saved as **UTF-8 with BOM** to preserve Unicode
characters (emoji, Arabic text, etc.) after conversion.

---

## 🛠 Troubleshooting

| Problem | Solution |
|---------|----------|
| "PS2EXE module not found" | Click `Build EXE` → accept install prompt |
| "Unknown parameter: -x86" | Update PS2EXE: `Update-Module ps2exe -Force` |
| Build succeeds but EXE does nothing | Add `-STA` if your script has UI |
| Console window flashes | Enable `No Console Window` |
| Arabic/Unicode shows as `????` | Save your `.ps1` as UTF-8 with BOM |
| AV blocks the EXE | Sign it, or exclude the folder |

---

## 🏗 Architecture

The entire tool is a **single PowerShell file** (`PS2EXE_Builder.ps1`)
with no external dependencies. Internally it uses:

- **WPF** for the UI (via `XamlReader`)
- **PS2EXE module** for the actual compilation
- **ConcurrentQueue-free** design — no threading issues
- **Async patterns** with `Dispatcher.Invoke` for responsive UI

For more detail, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## 📝 Changelog

See [CHANGELOG.md](CHANGELOG.md) for full version history.

### Recent — v0.01
- x86 / x64 / Auto / Both architecture selection
- Overwrite protection dialog
- Cancel-safe build process
- Live command preview updates
- Full theme coverage for new controls

---

## 🤝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

Quick rules:
- One feature per pull request
- Preserve UTF-8 with BOM encoding
- Test on PowerShell 5.1 AND 7
- Update CHANGELOG.md

---

## 📄 License

[MIT](LICENSE) — free for personal and commercial use.

---

## 🙏 Acknowledgments

- [PS2EXE](https://github.com/MScholtes/PS2EXE) by Markus Scholtes
- [Snw-Ollama-Chat](https://github.com/ameensnw/snw-ollama-chat) — sibling project sharing the design system

---

## 📬 Contact

- **Issues**: [github.com/AmeenSnw/Snw-Ps2Exe-Bulilder/issues](https://github.com/AmeenSnw/Snw-Ps2Exe-Bulilder/issues)
- **Discussions**: [github.com/AmeenSnw/Snw-Ps2Exe-Bulilder/discussions](https://github.com/AmeenSnw/Snw-Ps2Exe-Bulilder/discussions)
