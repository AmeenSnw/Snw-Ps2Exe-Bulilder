Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# ==================== App Info ====================
$script:AppVersion  = "0.01"
$script:AppDataDir  = Join-Path $env:APPDATA "Snw-Ps2Exe-Builder"
$script:SettingsFile = Join-Path $script:AppDataDir "settings.json"
if (-not (Test-Path $script:AppDataDir)) { New-Item -ItemType Directory -Path $script:AppDataDir -Force | Out-Null }

# ==================== Design System ====================
$script:Palette = @{
    Light = @{
        Bg="#FFFFFF"; BgSecondary="#F7F8FA"; BgTertiary="#EEF0F4"
        Border="#E5E7EB"; Text="#111827"; TextMuted="#4B5563"; TextSubtle="#6B7280"
        Accent="#2563EB"; AccentHover="#1D4ED8"; AccentSoft="#EFF6FF"
        Success="#10B981"; Danger="#DC2626"; Warning="#F59E0B"
        InputBg="#FFFFFF"; ButtonBg="#E5E7EB"; ButtonText="#1F2937"
        CodeBg="#F6F8FA"; CodeBorder="#D0D7DE"; CodeText="#1F2328"
    }
    Dark = @{
        Bg="#0F1115"; BgSecondary="#181B21"; BgTertiary="#22262E"
        Border="#2D323C"; Text="#E5E7EB"; TextMuted="#9CA3AF"; TextSubtle="#94A3B8"
        Accent="#3B82F6"; AccentHover="#60A5FA"; AccentSoft="#1E3A5F"
        Success="#34D399"; Danger="#F87171"; Warning="#FBBF24"
        InputBg="#181B21"; ButtonBg="#252A34"; ButtonText="#E5E7EB"
        CodeBg="#14181F"; CodeBorder="#2D323C"; CodeText="#E5E7EB"
    }
}

# ==================== Runtime State ====================
$script:IsDarkMode       = $true
$script:IsBuilding       = $false
$script:Ps2ExeAvailable  = $false
$script:EmbeddedFiles    = New-Object System.Collections.ArrayList
$script:ActiveBuildPs    = $null
$script:ActiveBuildAsync = $null
$script:CancelRequested  = $false

# ==================== Helpers ====================
function Brush([string]$hex) {
    try { return [System.Windows.Media.BrushConverter]::new().ConvertFromString($hex) }
    catch { return [System.Windows.Media.Brushes]::Gray }
}
function Get-Color {
    param([string]$Key)
    $mode = if ($script:IsDarkMode) { "Dark" } else { "Light" }
    return $script:Palette[$mode][$Key]
}
function Get-Brush2 { param([string]$Key) return Brush (Get-Color $Key) }

# ==================== PS2EXE Detection ====================
function Test-Ps2ExeInstalled {
    try {
        $mod = Get-Module -ListAvailable -Name ps2exe -ErrorAction SilentlyContinue
        return ($null -ne $mod -and @($mod).Count -gt 0)
    } catch { return $false }
}

function Get-Ps2ExeVersion {
    try {
        $mod = Get-Module -ListAvailable -Name ps2exe | Select-Object -First 1
        if ($mod) { return $mod.Version.ToString() }
        return $null
    } catch { return $null }
}

# ==================== Settings ====================
function Save-Settings {
    try {
        $cfg = [ordered]@{ Version = $script:AppVersion; IsDarkMode = $script:IsDarkMode }
        [System.IO.File]::WriteAllText($script:SettingsFile, ($cfg | ConvertTo-Json -Depth 4), [System.Text.Encoding]::UTF8)
    } catch {}
}
function Load-Settings {
    if (-not (Test-Path $script:SettingsFile)) { return }
    try {
        $cfg = ([System.IO.File]::ReadAllText($script:SettingsFile, [System.Text.Encoding]::UTF8)) | ConvertFrom-Json
        if ($null -ne $cfg.IsDarkMode) { $script:IsDarkMode = [bool]$cfg.IsDarkMode }
    } catch {}
}
Load-Settings

# ==================== XAML ====================
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        x:Name="MainWindow" Title="SNW-PS2EXE-Builder" Height="800" Width="1000"
        WindowStartupLocation="CenterScreen" Background="#F7F8FA" FontFamily="Segoe UI">
    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="56"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Border x:Name="HeaderBar" Grid.Row="0" Background="#FFFFFF"
                BorderBrush="#E5E7EB" BorderThickness="0,0,0,1" Padding="16,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock x:Name="BrandTitle" Text="SNW-PS2EXE-Builder" FontSize="16" FontWeight="SemiBold"
                               Foreground="#111827" VerticalAlignment="Center"/>
                    <Border x:Name="Ps2ExeBadge" Background="#FEF3C7" CornerRadius="6" Padding="8,3" Margin="12,0,0,0" VerticalAlignment="Center">
                        <TextBlock x:Name="Ps2ExeBadgeText" Text="Checking..." FontSize="11" FontWeight="SemiBold" Foreground="#92400E"/>
                    </Border>
                </StackPanel>
                <Button x:Name="HeaderThemeBtn" Grid.Column="1" Content="Light" Height="32" Padding="12,0"
                        Background="Transparent" BorderThickness="1" BorderBrush="#E5E7EB" FontSize="12" FontWeight="SemiBold"
                        Foreground="#4B5563" VerticalAlignment="Center" Cursor="Hand" ToolTip="Toggle Light / Dark theme"/>
            </Grid>
        </Border>

        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Padding="20,16,20,16">
            <StackPanel>
                <!-- Source -->
                <Border x:Name="SourceCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                    <StackPanel>
                        <TextBlock x:Name="SourceTitle" Text="Source" FontSize="14" FontWeight="SemiBold" Foreground="#111827" Margin="0,0,0,12"/>
                        <Grid Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="90"/><ColumnDefinition Width="*"/><ColumnDefinition Width="90"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Script (.ps1):" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="ScriptPathBox" Grid.Column="1" Height="30" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                            <Button x:Name="BrowseScriptBtn" Grid.Column="2" Content="Browse" Height="30" Margin="8,0,0,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="13"/>
                        </Grid>
                        <Grid Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="90"/><ColumnDefinition Width="*"/><ColumnDefinition Width="90"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Output (.exe):" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="OutputPathBox" Grid.Column="1" Height="30" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                            <Button x:Name="BrowseOutputBtn" Grid.Column="2" Content="Browse" Height="30" Margin="8,0,0,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="13"/>
                        </Grid>
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="90"/><ColumnDefinition Width="*"/><ColumnDefinition Width="90"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Icon (.ico):" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="IconPathBox" Grid.Column="1" Height="30" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center" ToolTip="Optional .ico file"/>
                            <Button x:Name="BrowseIconBtn" Grid.Column="2" Content="Browse" Height="30" Margin="8,0,0,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="13"/>
                        </Grid>
                    </StackPanel>
                </Border>

                <!-- Metadata -->
                <Border x:Name="MetaCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                    <StackPanel>
                        <TextBlock x:Name="MetaTitle" Text="Metadata" FontSize="14" FontWeight="SemiBold" Foreground="#111827" Margin="0,0,0,12"/>
                        <Grid Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Title:" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="TitleBox" Grid.Column="1" Height="28" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                        </Grid>
                        <Grid Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Description:" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="DescBox" Grid.Column="1" Height="28" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                        </Grid>
                        <Grid Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Company:" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="CompanyBox" Grid.Column="1" Height="28" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                        </Grid>
                        <Grid Margin="0,0,0,8"><Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Product:" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="ProductBox" Grid.Column="1" Height="28" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center"/>
                        </Grid>
                        <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="90"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" Text="Version:" VerticalAlignment="Center" FontSize="13" Foreground="#4B5563"/>
                            <TextBox x:Name="VersionBox" Grid.Column="1" Height="28" Padding="6" FontSize="13" Background="#F7F8FA" BorderBrush="#E5E7EB" VerticalContentAlignment="Center" ToolTip="Format: 1.2.3.4"/>
                        </Grid>
                    </StackPanel>
                </Border>

                <!-- Architecture -->
                <Border x:Name="ArchCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                    <StackPanel>
                        <TextBlock x:Name="ArchTitle" Text="Target Architecture" FontSize="14" FontWeight="SemiBold" Foreground="#111827" Margin="0,0,0,12"/>
                        <WrapPanel Orientation="Horizontal">
                            <RadioButton x:Name="ArchAutoRadio" Content="Auto (match source)" GroupName="Arch" FontSize="13" Margin="0,0,24,8" VerticalContentAlignment="Center"/>
                            <RadioButton x:Name="ArchX86Radio"  Content="x86 (32-bit)"        GroupName="Arch" FontSize="13" Margin="0,0,24,8" VerticalContentAlignment="Center"/>
                            <RadioButton x:Name="ArchX64Radio"  Content="x64 (64-bit)"        GroupName="Arch" FontSize="13" Margin="0,0,24,8" VerticalContentAlignment="Center"/>
                            <RadioButton x:Name="ArchBothRadio" Content="Both (build 2 EXEs)" GroupName="Arch" FontSize="13" Margin="0,0,0,8" VerticalContentAlignment="Center"/>
                        </WrapPanel>
                        <TextBlock x:Name="ArchHintText" Text="Auto: let PS2EXE pick. x86/x64: force target. Both: build two EXEs." FontSize="11" Foreground="#6B7280" Margin="0,4,0,0" TextWrapping="Wrap"/>
                    </StackPanel>
                </Border>

                <!-- Options -->
                <Border x:Name="OptionsCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                    <StackPanel>
                        <TextBlock x:Name="OptionsTitle" Text="Options" FontSize="14" FontWeight="SemiBold" Foreground="#111827" Margin="0,0,0,12"/>
                        <CheckBox x:Name="NoConsoleCheck" Content="No Console Window (silent GUI app)" FontSize="13" Margin="0,4,0,4"/>
                        <CheckBox x:Name="RequireAdminCheck" Content="Require Administrator privileges" FontSize="13" Margin="0,4,0,4"/>
                        <CheckBox x:Name="StaModeCheck" Content="STA mode (required for WPF / WinForms UI)" FontSize="13" Margin="0,4,0,4"/>
                        <CheckBox x:Name="EmbedFilesCheck" Content="Embed external files into EXE" FontSize="13" Margin="0,4,0,4"/>
                    </StackPanel>
                </Border>

                <!-- Embedded Files -->
                <Border x:Name="EmbedCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12" Opacity="0.5" IsEnabled="False">
                    <StackPanel>
                        <Grid Margin="0,0,0,10">
                            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                            <TextBlock Grid.Column="0" x:Name="EmbedTitle" Text="Embedded Files" FontSize="14" FontWeight="SemiBold" Foreground="#111827" VerticalAlignment="Center"/>
                            <Button x:Name="AddEmbedBtn" Grid.Column="1" Content="+ Add Files" Height="28" Padding="12,0" Margin="0,0,6,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="12"/>
                            <Button x:Name="RemoveEmbedBtn" Grid.Column="2" Content="Remove" Height="28" Padding="12,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="12"/>
                        </Grid>
                        <ListBox x:Name="EmbedList" Height="120" Background="#F7F8FA" BorderBrush="#E5E7EB" BorderThickness="1" FontFamily="Consolas" FontSize="12"/>
                    </StackPanel>
                </Border>

                <!-- Command Preview -->
                <Border x:Name="PreviewCard" Background="White" BorderBrush="#E5E7EB" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                    <StackPanel>
                        <TextBlock x:Name="PreviewTitle" Text="Command Preview" FontSize="14" FontWeight="SemiBold" Foreground="#111827" Margin="0,0,0,10"/>
                        <Border Background="#F6F8FA" BorderBrush="#D0D7DE" BorderThickness="1" CornerRadius="6" Padding="10">
                            <TextBox x:Name="CommandPreviewBox" IsReadOnly="True" FontFamily="Consolas" FontSize="12"
                                     Background="Transparent" BorderThickness="0" TextWrapping="Wrap"
                                     Foreground="#1F2328" VerticalScrollBarVisibility="Auto" MaxHeight="140"/>
                        </Border>
                    </StackPanel>
                </Border>
            </StackPanel>
        </ScrollViewer>

        <Border Grid.Row="2" Background="White" BorderBrush="#E5E7EB" BorderThickness="0,1,0,0" Padding="20,12">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock x:Name="StatusText" Grid.Column="0" Text="Ready" FontSize="12" Foreground="#6B7280" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                <Button x:Name="CancelBtn" Grid.Column="1" Content="Cancel" Height="36" Width="100" Margin="0,0,8,0" Background="#E5E7EB" BorderThickness="0" Cursor="Hand" FontSize="13" IsEnabled="False"/>
                <Button x:Name="BuildBtn" Grid.Column="2" Content="Build EXE" Height="36" Width="130" Background="#2563EB" Foreground="White" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand" FontSize="13"/>
            </Grid>
        </Border>
    </Grid>
</Window>
"@

try {
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $script:Window = [Windows.Markup.XamlReader]::Load($reader)
} catch {
    [System.Windows.MessageBox]::Show("XAML Error: $($_.Exception.Message)", "Fatal Error")
    exit
}

# ==================== FindName ====================
$script:HeaderBar         = $script:Window.FindName("HeaderBar")
$script:BrandTitle        = $script:Window.FindName("BrandTitle")
$script:Ps2ExeBadge       = $script:Window.FindName("Ps2ExeBadge")
$script:Ps2ExeBadgeText   = $script:Window.FindName("Ps2ExeBadgeText")
$script:HeaderThemeBtn    = $script:Window.FindName("HeaderThemeBtn")
$script:SourceCard        = $script:Window.FindName("SourceCard")
$script:SourceTitle       = $script:Window.FindName("SourceTitle")
$script:ScriptPathBox     = $script:Window.FindName("ScriptPathBox")
$script:OutputPathBox     = $script:Window.FindName("OutputPathBox")
$script:IconPathBox       = $script:Window.FindName("IconPathBox")
$script:BrowseScriptBtn   = $script:Window.FindName("BrowseScriptBtn")
$script:BrowseOutputBtn   = $script:Window.FindName("BrowseOutputBtn")
$script:BrowseIconBtn     = $script:Window.FindName("BrowseIconBtn")
$script:MetaCard          = $script:Window.FindName("MetaCard")
$script:MetaTitle         = $script:Window.FindName("MetaTitle")
$script:TitleBox          = $script:Window.FindName("TitleBox")
$script:DescBox           = $script:Window.FindName("DescBox")
$script:CompanyBox        = $script:Window.FindName("CompanyBox")
$script:ProductBox        = $script:Window.FindName("ProductBox")
$script:VersionBox        = $script:Window.FindName("VersionBox")
$script:ArchCard          = $script:Window.FindName("ArchCard")
$script:ArchTitle         = $script:Window.FindName("ArchTitle")
$script:ArchAutoRadio     = $script:Window.FindName("ArchAutoRadio")
$script:ArchX86Radio      = $script:Window.FindName("ArchX86Radio")
$script:ArchX64Radio      = $script:Window.FindName("ArchX64Radio")
$script:ArchBothRadio     = $script:Window.FindName("ArchBothRadio")
$script:ArchHintText      = $script:Window.FindName("ArchHintText")
$script:OptionsCard       = $script:Window.FindName("OptionsCard")
$script:OptionsTitle      = $script:Window.FindName("OptionsTitle")
$script:NoConsoleCheck    = $script:Window.FindName("NoConsoleCheck")
$script:RequireAdminCheck = $script:Window.FindName("RequireAdminCheck")
$script:StaModeCheck      = $script:Window.FindName("StaModeCheck")
$script:EmbedFilesCheck   = $script:Window.FindName("EmbedFilesCheck")
$script:EmbedCard         = $script:Window.FindName("EmbedCard")
$script:EmbedTitle        = $script:Window.FindName("EmbedTitle")
$script:AddEmbedBtn       = $script:Window.FindName("AddEmbedBtn")
$script:RemoveEmbedBtn    = $script:Window.FindName("RemoveEmbedBtn")
$script:EmbedList         = $script:Window.FindName("EmbedList")
$script:PreviewCard       = $script:Window.FindName("PreviewCard")
$script:PreviewTitle      = $script:Window.FindName("PreviewTitle")
$script:CommandPreviewBox = $script:Window.FindName("CommandPreviewBox")
$script:StatusText        = $script:Window.FindName("StatusText")
$script:CancelBtn         = $script:Window.FindName("CancelBtn")
$script:BuildBtn          = $script:Window.FindName("BuildBtn")

# ==================== Defaults ====================
$script:NoConsoleCheck.IsChecked = $true
$script:StaModeCheck.IsChecked = $true
$script:ArchAutoRadio.IsChecked = $true
$script:VersionBox.Text = "1.0.0.0"

# ==================== Theme ====================
function Update-Ps2ExeBadge {
    if ($script:Ps2ExeAvailable) {
        $v = Get-Ps2ExeVersion
        $script:Ps2ExeBadge.Background = Brush "#D1FAE5"
        $script:Ps2ExeBadgeText.Text = "PS2EXE ready" + $(if ($v) { " v$v" } else { "" })
        $script:Ps2ExeBadgeText.Foreground = Brush "#065F46"
    } else {
        $script:Ps2ExeBadge.Background = Brush "#FEE2E2"
        $script:Ps2ExeBadgeText.Text = "PS2EXE not installed"
        $script:Ps2ExeBadgeText.Foreground = Brush "#991B1B"
    }
}

function Update-ArchHint {
    if ($null -eq $script:ArchHintText -or $null -eq $script:ArchBothRadio) { return }
    if ($script:ArchBothRadio.IsChecked) {
        $script:ArchHintText.Text = "Both mode appends _x86 / _x64 to the output. e.g. app.exe -> app_x86.exe + app_x64.exe"
        $script:ArchHintText.Foreground = Get-Brush2 "Accent"
    } else {
        $script:ArchHintText.Text = "Auto: let PS2EXE pick. x86/x64: force target. Both: build two EXEs."
        $script:ArchHintText.Foreground = Get-Brush2 "TextSubtle"
    }
}

function Apply-Theme {
    if ($null -eq $script:Window) { return }
    $bg = Get-Brush2 "BgSecondary"
    $bgCard = Get-Brush2 "Bg"
    $border = Get-Brush2 "Border"
    $fg = Get-Brush2 "Text"
    $muted = Get-Brush2 "TextMuted"

    $script:Window.Background = $bg
    $script:HeaderBar.Background = $bgCard
    $script:HeaderBar.BorderBrush = $border
    $script:BrandTitle.Foreground = $fg
    $script:HeaderThemeBtn.Content = if ($script:IsDarkMode) { "Light" } else { "Dark" }
    $script:HeaderThemeBtn.Foreground = $muted
    $script:HeaderThemeBtn.BorderBrush = $border

    foreach ($card in @($script:SourceCard, $script:MetaCard, $script:ArchCard, $script:OptionsCard, $script:EmbedCard, $script:PreviewCard)) {
        $card.Background = $bgCard
        $card.BorderBrush = $border
    }
    foreach ($title in @($script:SourceTitle, $script:MetaTitle, $script:ArchTitle, $script:OptionsTitle, $script:EmbedTitle, $script:PreviewTitle)) {
        $title.Foreground = $fg
    }
    foreach ($tb in @($script:ScriptPathBox, $script:OutputPathBox, $script:IconPathBox, $script:TitleBox, $script:DescBox, $script:CompanyBox, $script:ProductBox, $script:VersionBox)) {
        $tb.Background = Get-Brush2 "InputBg"
        $tb.Foreground = $fg
        $tb.BorderBrush = $border
        $tb.CaretBrush = $fg
    }
    foreach ($cb in @($script:NoConsoleCheck, $script:RequireAdminCheck, $script:StaModeCheck, $script:EmbedFilesCheck)) {
        $cb.Foreground = $fg
    }
    foreach ($rb in @($script:ArchAutoRadio, $script:ArchX86Radio, $script:ArchX64Radio, $script:ArchBothRadio)) {
        $rb.Foreground = $fg
    }
    $script:EmbedList.Background = Get-Brush2 "InputBg"
    $script:EmbedList.Foreground = $fg
    $script:EmbedList.BorderBrush = $border
    $script:CommandPreviewBox.Foreground = Get-Brush2 "CodeText"
    $script:StatusText.Foreground = $muted

    $script:BuildBtn.Background = Get-Brush2 "Accent"
    $script:CancelBtn.Background = Get-Brush2 "ButtonBg"
    $script:CancelBtn.Foreground = Get-Brush2 "ButtonText"
    foreach ($btn in @($script:AddEmbedBtn, $script:RemoveEmbedBtn, $script:BrowseScriptBtn, $script:BrowseOutputBtn, $script:BrowseIconBtn)) {
        $btn.Background = Get-Brush2 "ButtonBg"
        $btn.Foreground = Get-Brush2 "ButtonText"
    }

    Update-Ps2ExeBadge
    Update-ArchHint
}

$script:HeaderThemeBtn.Add_Click({
    $script:IsDarkMode = -not $script:IsDarkMode
    Apply-Theme
    Save-Settings
})

# ==================== File Pickers ====================
function Pick-Script {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = "PowerShell Scripts (*.ps1)|*.ps1|All Files (*.*)|*.*"
    if ($dlg.ShowDialog()) {
        $script:ScriptPathBox.Text = $dlg.FileName
        if ([string]::IsNullOrWhiteSpace($script:OutputPathBox.Text)) {
            $script:OutputPathBox.Text = [System.IO.Path]::ChangeExtension($dlg.FileName, ".exe")
        }
        if ([string]::IsNullOrWhiteSpace($script:TitleBox.Text)) {
            $script:TitleBox.Text = [System.IO.Path]::GetFileNameWithoutExtension($dlg.FileName)
            $script:ProductBox.Text = $script:TitleBox.Text
        }
    }
}
function Pick-Output {
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = "Executable (*.exe)|*.exe|All Files (*.*)|*.*"
    $dlg.DefaultExt = ".exe"
    if (-not [string]::IsNullOrWhiteSpace($script:ScriptPathBox.Text)) {
        $dlg.FileName = [System.IO.Path]::GetFileNameWithoutExtension($script:ScriptPathBox.Text) + ".exe"
        try { $dlg.InitialDirectory = [System.IO.Path]::GetDirectoryName($script:ScriptPathBox.Text) } catch {}
    }
    if ($dlg.ShowDialog()) { $script:OutputPathBox.Text = $dlg.FileName }
}
function Pick-Icon {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = "Icon Files (*.ico)|*.ico|All Files (*.*)|*.*"
    if ($dlg.ShowDialog()) { $script:IconPathBox.Text = $dlg.FileName }
}
$script:BrowseScriptBtn.Add_Click({ Pick-Script })
$script:BrowseOutputBtn.Add_Click({ Pick-Output })
$script:BrowseIconBtn.Add_Click({ Pick-Icon })

# ==================== Embedded Files ====================
function Add-EmbedFiles {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Multiselect = $true
    $dlg.Filter = "All Files (*.*)|*.*"
    if ($dlg.ShowDialog()) {
        foreach ($f in $dlg.FileNames) {
            if (-not $script:EmbeddedFiles.Contains($f)) {
                [void]$script:EmbeddedFiles.Add($f)
                [void]$script:EmbedList.Items.Add($f)
            }
        }
    }
}
function Remove-EmbedFile {
    $sel = $script:EmbedList.SelectedItem
    if ($sel) {
        [void]$script:EmbeddedFiles.Remove([string]$sel)
        $script:EmbedList.Items.Remove($sel)
    }
}
$script:AddEmbedBtn.Add_Click({ Add-EmbedFiles })
$script:RemoveEmbedBtn.Add_Click({ Remove-EmbedFile })

$script:EmbedFilesCheck.Add_Checked({
    $script:EmbedCard.IsEnabled = $true
    $script:EmbedCard.Opacity = 1
})
$script:EmbedFilesCheck.Add_Unchecked({
    $script:EmbedCard.IsEnabled = $false
    $script:EmbedCard.Opacity = 0.5
})

# ==================== Architecture Flags ====================
function Get-ArchFlags {
    if ($script:ArchBothRadio.IsChecked) {
        return @(
            @{ Suffix = "_x86"; Flag = "-x86" },
            @{ Suffix = "_x64"; Flag = "-x64" }
        )
    }
    if ($script:ArchX86Radio.IsChecked) { return @( @{ Suffix = ""; Flag = "-x86" } ) }
    if ($script:ArchX64Radio.IsChecked) { return @( @{ Suffix = ""; Flag = "-x64" } ) }
    return @( @{ Suffix = ""; Flag = "" } )
}

# ==================== Command Builder ====================
function Build-CommandForArch {
    param([string]$Flag = "", [string]$OutFileOverride = $null)
    $inFile  = $script:ScriptPathBox.Text
    $outFile = if ($OutFileOverride) { $OutFileOverride } else { $script:OutputPathBox.Text }
    if ([string]::IsNullOrWhiteSpace($inFile)) { return $null }
    if ([string]::IsNullOrWhiteSpace($outFile)) { $outFile = [System.IO.Path]::ChangeExtension($inFile, ".exe") }

    $parts = @("Invoke-PS2EXE")
    $parts += "-inputFile `"$inFile`""
    $parts += "-outputFile `"$outFile`""
    if (-not [string]::IsNullOrWhiteSpace($script:IconPathBox.Text)) { $parts += "-iconFile `"$($script:IconPathBox.Text)`"" }
    if (-not [string]::IsNullOrWhiteSpace($script:TitleBox.Text))     { $parts += "-title `"$($script:TitleBox.Text)`"" }
    if (-not [string]::IsNullOrWhiteSpace($script:DescBox.Text))      { $parts += "-description `"$($script:DescBox.Text)`"" }
    if (-not [string]::IsNullOrWhiteSpace($script:CompanyBox.Text))   { $parts += "-company `"$($script:CompanyBox.Text)`"" }
    if (-not [string]::IsNullOrWhiteSpace($script:ProductBox.Text))   { $parts += "-product `"$($script:ProductBox.Text)`"" }
    if (-not [string]::IsNullOrWhiteSpace($script:VersionBox.Text))   { $parts += "-version `"$($script:VersionBox.Text)`"" }
    if ($script:NoConsoleCheck.IsChecked)    { $parts += "-noConsole" }
    if ($script:RequireAdminCheck.IsChecked) { $parts += "-requireAdmin" }
    if ($script:StaModeCheck.IsChecked)      { $parts += "-STA" }
    if (-not [string]::IsNullOrWhiteSpace($Flag)) { $parts += $Flag }
    if ($script:EmbedFilesCheck.IsChecked -and $script:EmbeddedFiles.Count -gt 0) {
        $parts += "-embedFiles"
        foreach ($f in $script:EmbeddedFiles) { $parts += "`"$f`"" }
    }
    return ($parts -join " ")
}

function Build-CommandPreview {
    if ($null -eq $script:ScriptPathBox) { return "# (select a script file first)" }
    $archs = Get-ArchFlags
    if ($archs.Count -eq 1 -and $archs[0].Suffix -eq "") {
        $cmd = Build-CommandForArch -Flag $archs[0].Flag
        if (-not $cmd) { return "# (select a script file first)" }
        return $cmd
    }
    $baseOut = $script:OutputPathBox.Text
    if ([string]::IsNullOrWhiteSpace($baseOut)) {
        $baseOut = if ($script:ScriptPathBox.Text) { [System.IO.Path]::ChangeExtension($script:ScriptPathBox.Text, ".exe") } else { "output.exe" }
    }
    $dir  = ""
    $name = ""
    try {
        $dir  = [System.IO.Path]::GetDirectoryName($baseOut)
        $name = [System.IO.Path]::GetFileNameWithoutExtension($baseOut)
        $ext  = [System.IO.Path]::GetExtension($baseOut)
        if ([string]::IsNullOrWhiteSpace($ext)) { $ext = ".exe" }
        if ([string]::IsNullOrWhiteSpace($name)) { $name = "output" }
    } catch { return "# invalid output path" }

    $lines = @("# --- Both mode: builds two EXEs ---")
    foreach ($a in $archs) {
        $outFile = if ($dir) { Join-Path $dir "$name$($a.Suffix)$ext" } else { "$name$($a.Suffix)$ext" }
        $cmd = Build-CommandForArch -Flag $a.Flag -OutFileOverride $outFile
        $lines += $cmd
        $lines += ""
    }
    return ($lines -join "`n")
}

function Update-Preview {
    if ($null -eq $script:CommandPreviewBox) { return }
    try { $script:CommandPreviewBox.Text = Build-CommandPreview } catch {}
}

# Wire up live preview
foreach ($tb in @($script:ScriptPathBox, $script:OutputPathBox, $script:IconPathBox, $script:TitleBox, $script:DescBox, $script:CompanyBox, $script:ProductBox, $script:VersionBox)) {
    if ($tb) { $tb.Add_TextChanged({ Update-Preview }) }
}
foreach ($cb in @($script:NoConsoleCheck, $script:RequireAdminCheck, $script:StaModeCheck, $script:EmbedFilesCheck)) {
    if ($cb) { $cb.Add_Checked({ Update-Preview }); $cb.Add_Unchecked({ Update-Preview }) }
}
foreach ($rb in @($script:ArchAutoRadio, $script:ArchX86Radio, $script:ArchX64Radio, $script:ArchBothRadio)) {
    if ($rb) { $rb.Add_Checked({ Update-ArchHint; Update-Preview }) }
}

# ==================== Build State ====================
function Set-BuildState {
    param([bool]$Building)
    $script:IsBuilding = $Building
    $script:BuildBtn.IsEnabled = -not $Building
    $script:CancelBtn.IsEnabled = $Building
    $script:BuildBtn.Content = if ($Building) { "Building..." } else { "Build EXE" }
    if ($Building) { $script:StatusText.Foreground = Get-Brush2 "Warning" }
    if (-not $Building) { $script:CancelRequested = $false }
}

# ==================== Install PS2EXE ====================
function Show-InstallPs2ExeDialog {
    $ans = [System.Windows.MessageBox]::Show(
        "PS2EXE module is not installed.`n`nInstall it now from PowerShell Gallery?`n(Requires internet; CurrentUser scope)`n`nCommand: Install-Module ps2exe -Scope CurrentUser -Force",
        "PS2EXE Required", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
    if ($ans -ne [System.Windows.MessageBoxResult]::Yes) { return }
    $script:StatusText.Text = "Installing PS2EXE (may take 1-2 minutes)..."
    $script:StatusText.Foreground = Get-Brush2 "Warning"
    $script:Window.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
    try {
        $ps = [PowerShell]::Create()
        [void]$ps.AddScript("Install-Module ps2exe -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop")
        $async = $ps.BeginInvoke()
        while (-not $async.IsCompleted) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 100
        }
        $err = $ps.Streams.Error
        try { $null = $ps.EndInvoke($async) } catch {}
        $ps.Dispose()
        if ($err -and $err.Count -gt 0) {
            [System.Windows.MessageBox]::Show("Install failed:`n$($err[0].ToString())", "Error") | Out-Null
            $script:StatusText.Text = "PS2EXE install failed"
            $script:StatusText.Foreground = Get-Brush2 "Danger"
        } else {
            $script:Ps2ExeAvailable = Test-Ps2ExeInstalled
            Update-Ps2ExeBadge
            $script:StatusText.Text = if ($script:Ps2ExeAvailable) { "PS2EXE installed successfully" } else { "PS2EXE install may have failed" }
            $script:StatusText.Foreground = if ($script:Ps2ExeAvailable) { Get-Brush2 "Success" } else { Get-Brush2 "Warning" }
        }
    } catch {
        [System.Windows.MessageBox]::Show("Error: $($_.Exception.Message)", "Error") | Out-Null
        $script:StatusText.Text = "Install error"
        $script:StatusText.Foreground = Get-Brush2 "Danger"
    }
}

# ==================== Build ====================
function Invoke-Build {
    if ($script:IsBuilding) { return }
    if (-not $script:Ps2ExeAvailable) {
        Show-InstallPs2ExeDialog
        if (-not $script:Ps2ExeAvailable) { return }
    }

    $inFile = $script:ScriptPathBox.Text.Trim()
    if ([string]::IsNullOrWhiteSpace($inFile) -or -not (Test-Path $inFile)) {
        [System.Windows.MessageBox]::Show("Please select a valid .ps1 script.", "Missing Input") | Out-Null
        return
    }
    $baseOut = $script:OutputPathBox.Text.Trim()
    if ([string]::IsNullOrWhiteSpace($baseOut)) {
        $baseOut = [System.IO.Path]::ChangeExtension($inFile, ".exe")
        $script:OutputPathBox.Text = $baseOut
    }

    $archs = Get-ArchFlags
    $isBoth = ($archs.Count -gt 1)

    $dir  = ""
    $name = ""
    $ext  = ".exe"
    try {
        $dir  = [System.IO.Path]::GetDirectoryName($baseOut)
        $name = [System.IO.Path]::GetFileNameWithoutExtension($baseOut)
        $e    = [System.IO.Path]::GetExtension($baseOut)
        if (-not [string]::IsNullOrWhiteSpace($e)) { $ext = $e }
    } catch {
        [System.Windows.MessageBox]::Show("Invalid output path.", "Error") | Out-Null
        return
    }

    # Confirm overwrite if files exist
    $targets = @()
    foreach ($a in $archs) {
        $outFile = if ($a.Suffix) { if ($dir) { Join-Path $dir "$name$($a.Suffix)$ext" } else { "$name$($a.Suffix)$ext" } } else { $baseOut }
        $targets += @{ Arch = $a; Out = $outFile }
    }
    $existing = $targets | Where-Object { Test-Path $_.Out }
    if ($existing.Count -gt 0) {
        $fileList = ($existing | ForEach-Object { $_.Out }) -join "`n"
        $ans = [System.Windows.MessageBox]::Show("The following file(s) already exist and will be overwritten:`n`n$fileList`n`nContinue?",
            "Overwrite?", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
        if ($ans -ne [System.Windows.MessageBoxResult]::Yes) { return }
    }

    Set-BuildState $true
    $script:CancelRequested = $false
    $script:StatusText.Text = if ($isBoth) { "Building x86 + x64..." } else { "Building EXE..." }
    $script:Window.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)

    $builtFiles = @()
    $failed = @()

    try {
        foreach ($t in $targets) {
            if ($script:CancelRequested) {
                $script:StatusText.Text = "Build cancelled by user"
                $script:StatusText.Foreground = Get-Brush2 "Warning"
                break
            }

            $a = $t.Arch
            $outFile = $t.Out
            $label = if ($a.Flag) { $a.Flag } else { "auto" }
            $script:StatusText.Text = "Building $label -> $outFile"
            $script:StatusText.Foreground = Get-Brush2 "TextMuted"
            $script:Window.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)

            $cmdScript = Build-CommandForArch -Flag $a.Flag -OutFileOverride $outFile
            if (-not $cmdScript) {
                $failed += @{ Arch = $label; Out = $outFile; Error = "Invalid configuration" }
                continue
            }

            $ps = [PowerShell]::Create()
            [void]$ps.AddScript("Import-Module ps2exe -ErrorAction Stop")
            [void]$ps.AddScript($cmdScript)
            $async = $ps.BeginInvoke()
            $script:ActiveBuildPs = $ps
            $script:ActiveBuildAsync = $async

            while (-not $async.IsCompleted) {
                if ($script:CancelRequested) {
                    try { $ps.Stop() } catch {}
                    break
                }
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 100
            }

            $errors = $null
            if ($async.IsCompleted) {
                try { $null = $ps.EndInvoke($async) } catch {}
                $errors = $ps.Streams.Error
            }
            try { $ps.Dispose() } catch {}
            $script:ActiveBuildPs = $null
            $script:ActiveBuildAsync = $null

            if ($script:CancelRequested) { break }

            if ($errors -and $errors.Count -gt 0) {
                $msg = ($errors | ForEach-Object { $_.ToString() }) -join "`n"
                $failed += @{ Arch = $label; Out = $outFile; Error = $msg }
            } elseif (Test-Path $outFile) {
                $size = [math]::Round((Get-Item $outFile).Length / 1KB, 1)
                $builtFiles += @{ Arch = $label; Out = $outFile; Size = $size }
            } else {
                $failed += @{ Arch = $label; Out = $outFile; Error = "Output file not found after build" }
            }
        }

        # Report
        if ($script:CancelRequested -and $builtFiles.Count -eq 0) {
            $script:StatusText.Text = "Build cancelled"
            $script:StatusText.Foreground = Get-Brush2 "Warning"
        } elseif ($failed.Count -eq 0 -and $builtFiles.Count -gt 0) {
            $summary = ($builtFiles | ForEach-Object { "$($_.Arch): $($_.Out) ($($_.Size) KB)" }) -join "`n"
            $script:StatusText.Text = if ($isBoth) { "Built $($builtFiles.Count) EXEs successfully" } else { "Success: $($builtFiles[0].Out) ($($builtFiles[0].Size) KB)" }
            $script:StatusText.Foreground = Get-Brush2 "Success"
            $ans = [System.Windows.MessageBox]::Show(
                "Build complete!`n`n$summary`n`nOpen containing folder?",
                "Build Complete", [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Information)
            if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
                if ($isBoth -and $builtFiles.Count -gt 1) { Start-Process explorer.exe -ArgumentList "`"$dir`"" }
                else { Start-Process explorer.exe -ArgumentList "/select,`"$($builtFiles[0].Out)`"" }
            }
        } elseif ($builtFiles.Count -gt 0) {
            $okLines = ($builtFiles | ForEach-Object { "$($_.Arch): $($_.Out) ($($_.Size) KB)" }) -join "`n"
            $failLines = ($failed | ForEach-Object { "$($_.Arch): $($_.Error)" }) -join "`n"
            [System.Windows.MessageBox]::Show("Partial build:`n`nSUCCESS:`n$okLines`n`nFAILED:`n$failLines", "Partial Build") | Out-Null
            $script:StatusText.Text = "Partial: $($builtFiles.Count) OK, $($failed.Count) failed"
            $script:StatusText.Foreground = Get-Brush2 "Warning"
        } else {
            $failLines = ($failed | ForEach-Object { "$($_.Arch): $($_.Error)" }) -join "`n"
            [System.Windows.MessageBox]::Show("Build failed:`n`n$failLines", "Build Error") | Out-Null
            $script:StatusText.Text = "Build failed"
            $script:StatusText.Foreground = Get-Brush2 "Danger"
        }
    } catch {
        [System.Windows.MessageBox]::Show("Unexpected error:`n$($_.Exception.Message)", "Error") | Out-Null
        $script:StatusText.Text = "Build error"
        $script:StatusText.Foreground = Get-Brush2 "Danger"
    } finally {
        Set-BuildState $false
    }
}

$script:BuildBtn.Add_Click({ Invoke-Build })
$script:CancelBtn.Add_Click({
    $script:CancelRequested = $true
    if ($script:ActiveBuildPs) { try { $script:ActiveBuildPs.Stop() } catch {} }
    $script:StatusText.Text = "Cancelling..."
    $script:StatusText.Foreground = Get-Brush2 "Warning"
})

# ==================== Window Close Protection ====================
$script:Window.Add_Closing({
    param($s, $e)
    if ($script:IsBuilding) {
        $ans = [System.Windows.MessageBox]::Show(
            "A build is in progress. Cancel and exit?", "Exit?",
            [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
        if ($ans -ne [System.Windows.MessageBoxResult]::Yes) {
            $e.Cancel = $true; return
        }
        $script:CancelRequested = $true
        if ($script:ActiveBuildPs) { try { $script:ActiveBuildPs.Stop() } catch {} }
    }
})

# ==================== Startup ====================
$script:Ps2ExeAvailable = Test-Ps2ExeInstalled
Apply-Theme
Update-Preview

$script:Window.Add_Loaded({
    if (-not $script:Ps2ExeAvailable) {
        $script:StatusText.Text = "PS2EXE module not found - click Build to install, or install manually."
        $script:StatusText.Foreground = Get-Brush2 "Warning"
    } else {
        $script:StatusText.Text = "Ready"
    }
})

$null = $script:Window.ShowDialog()
