# Contributing to SNW-PS2EXE-Builder

Thanks for your interest! This project is small and focused, and any
contribution is welcome — from typo fixes to new features.

---

## Before you start

1. **Open an issue** for anything non-trivial (new features, big refactors)
2. **Search existing issues** to avoid duplicates
3. **One topic per PR** — don't mix unrelated changes

---

## Development setup

### Requirements

- Windows 10/11
- PowerShell 5.1 (Windows PowerShell) AND PowerShell 7+
- PS2EXE module: `Install-Module ps2exe -Scope CurrentUser`

### Running the tool

```powershell
# Just run the file — no build step
powershell -ExecutionPolicy Bypass -File "Snw-ps2exe-builder.ps1"
```

### Testing across PowerShell versions

```powershell
# Test 5.1
powershell.exe -ExecutionPolicy Bypass -File "Snw-ps2exe-builder.ps1"

# Test 7
pwsh.exe -ExecutionPolicy Bypass -File "Snw-ps2exe-builder.ps1"
```

---

## Coding rules

### Encoding (CRITICAL)
- **Save all `.ps1` files as UTF-8 with BOM**
- **Use CRLF line endings**
- **No Arabic or non-ASCII text in comments or strings** — it breaks on
  systems with legacy code pages

### Style
- 4-space indentation
- Use `$script:` scope for all globals
- Wrap UI event handlers in `try/catch`
- Null-check before touching UI elements
- Prefer `[void]$collection.Add(x)` over `$collection.Add(x)` (suppress output)

### UI conventions
- All new controls must support **both themes**
- All new text must use `Get-Brush2 "Key"` — no hardcoded hex in code
- Use the existing palette keys before adding new ones

### Naming
- Functions: `Verb-Noun` (PowerShell approved verbs)
- XAML names: `PascalCase` (e.g., `BuildBtn`, `ScriptPathBox`)
- Script variables: `$script:camelCase`

---

## Pull request checklist

Before submitting:

- [ ] Tested on PowerShell 5.1
- [ ] Tested on PowerShell 7+
- [ ] No new PowerShell warnings
- [ ] All new UI works in both Light and Dark themes
- [ ] File saved as UTF-8 with BOM
- [ ] CHANGELOG.md updated under `[Unreleased]`
- [ ] No hardcoded paths or secrets
- [ ] PR description explains what and why

---

## Commit message format

```
type(scope): short description

Longer explanation if needed.

Fixes #123
```

**Types**: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`

**Examples**:
```
feat(arch): add Both mode with _x86/_x64 suffixes
fix(theme): prevent null reference in Update-ArchHint
docs(readme): add screenshots section
```

---

## Reporting bugs

Use the [bug report template](.github/ISSUE_TEMPLATE/bug_report.md) and include:
- Windows version
- PowerShell version (`$PSVersionTable`)
- PS2EXE version (`Get-Module ps2exe -ListAvailable`)
- Steps to reproduce
- Expected vs actual behavior
- Screenshot if UI-related

---

## Feature requests

Use the [feature request template](.github/ISSUE_TEMPLATE/feature_request.md).
Include the problem you're trying to solve, not just the solution.

---

## License

By contributing, you agree your contributions are licensed under the MIT
License (see [LICENSE](LICENSE)).
