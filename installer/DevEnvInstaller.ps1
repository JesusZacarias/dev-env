<#
.SYNOPSIS
    Instalador gráfico de dev-env (Windows). Lo abre Instalar.bat.
.DESCRIPTION
    Formulario de configuración, progreso por pasos del bootstrap, log en vivo y diagnóstico visual (doctor -Json)
    con recomendaciones. Compatible con Windows PowerShell 5.1 (viene con Windows) y PowerShell 7.
    No instala nada por sí mismo: ejecuta bootstrap.ps1 y doctor.ps1 y muestra su salida.
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$Repo = Split-Path -Parent $PSScriptRoot
$ChezmoiCfg = Join-Path $HOME '.config\chezmoi\chezmoi.toml'

# ---------------------------------------------------------------- Interfaz (XAML)
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="dev-env · Instalador" Width="1020" Height="700" MinWidth="880" MinHeight="600"
        WindowStartupLocation="CenterScreen" Background="#11111B" FontFamily="Segoe UI" FontSize="14" Foreground="#CDD6F4">
  <Window.Resources>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#CDD6F4"/>
      <Setter Property="Background" Value="#313244"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="0,0,10,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#89B4FA"/>
      <Setter Property="Foreground" Value="#11111B"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#181825"/>
      <Setter Property="Foreground" Value="#CDD6F4"/>
      <Setter Property="BorderBrush" Value="#45475A"/>
      <Setter Property="Padding" Value="8,7"/>
      <Setter Property="CaretBrush" Value="#CDD6F4"/>
    </Style>
    <Style TargetType="CheckBox"><Setter Property="Foreground" Value="#CDD6F4"/><Setter Property="Margin" Value="0,5"/></Style>
    <Style TargetType="RadioButton"><Setter Property="Foreground" Value="#CDD6F4"/><Setter Property="Margin" Value="0,0,22,0"/></Style>
    <Style x:Key="Label" TargetType="TextBlock"><Setter Property="Margin" Value="0,14,0,5"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
    <Style x:Key="Help" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#A6ADC8"/><Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Margin" Value="0,5,0,0"/><Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="260"/><ColumnDefinition/></Grid.ColumnDefinitions>

    <!-- Barra lateral: pasos -->
    <Border Background="#181825" BorderBrush="#313244" BorderThickness="0,0,1,0">
      <DockPanel Margin="22,26">
        <StackPanel DockPanel.Dock="Top">
          <TextBlock Text="dev-env" FontSize="26" FontWeight="Bold"/>
          <TextBlock Text="Instalador del entorno" Foreground="#A6ADC8" Margin="0,2,0,26"/>
        </StackPanel>
        <TextBlock x:Name="SideFooter" DockPanel.Dock="Bottom" Foreground="#6C7086" FontSize="11" TextWrapping="Wrap"/>
        <StackPanel x:Name="StepsPanel"/>
      </DockPanel>
    </Border>

    <Grid Grid.Column="1" Margin="38,30,38,26">

      <!-- Página 1: configuración -->
      <Grid x:Name="PageConfig">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel>
          <TextBlock Text="Configura tu entorno" FontSize="28" FontWeight="SemiBold"/>
          <TextBlock Style="{StaticResource Help}" FontSize="13.5" Text="Revisa los datos y pulsa Instalar. Si es la primera vez en esta máquina, pulsa antes Simular: muestra lo que haría sin cambiar nada."/>
        </StackPanel>
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="0,10,0,10">
          <StackPanel Margin="0,0,14,0">
            <Border x:Name="SavedNote" Background="#1E1E2E" BorderBrush="#F9E2AF" BorderThickness="1" CornerRadius="8" Padding="12,10" Margin="0,8,0,0" Visibility="Collapsed">
              <TextBlock x:Name="SavedNoteText" Foreground="#F9E2AF" TextWrapping="Wrap"/>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="20"/><ColumnDefinition/></Grid.ColumnDefinitions>
              <StackPanel>
                <TextBlock Style="{StaticResource Label}" Text="Nombre (para git)"/>
                <TextBox x:Name="TxtName"/>
              </StackPanel>
              <StackPanel Grid.Column="2">
                <TextBlock Style="{StaticResource Label}" Text="Email (para git)"/>
                <TextBox x:Name="TxtEmail"/>
              </StackPanel>
            </Grid>
            <TextBlock Style="{StaticResource Label}" Text="Carpeta del vault de Obsidian"/>
            <DockPanel>
              <Button x:Name="BtnBrowse" DockPanel.Dock="Right" Style="{StaticResource Btn}" Margin="8,0,0,0" Padding="14,7" Content="Elegir…"/>
              <TextBox x:Name="TxtVault"/>
            </DockPanel>
            <TextBlock Style="{StaticResource Label}" Text="URL git del vault (opcional)"/>
            <TextBox x:Name="TxtVaultRepo"/>
            <TextBlock Style="{StaticResource Help}" Text="Si tus notas están en GitHub, pega la URL y se clonarán (inicia sesión con gh auth login si el repo es privado). Vacío = se crea un vault nuevo desde la plantilla."/>
            <TextBlock Style="{StaticResource Label}" Text="Perfil"/>
            <StackPanel Orientation="Horizontal">
              <RadioButton x:Name="RbMinimal" GroupName="perfil" Content="Mínimo"/>
              <RadioButton x:Name="RbNormal" GroupName="perfil" Content="Normal" IsChecked="True"/>
              <RadioButton x:Name="RbFull" GroupName="perfil" Content="Completo"/>
            </StackPanel>
            <TextBlock x:Name="ProfileHelp" Style="{StaticResource Help}"/>
            <CheckBox x:Name="ChkSkipGui" Margin="0,16,0,5" Content="Sin apps gráficas (sólo herramientas de terminal)"/>
            <TextBlock x:Name="FormError" Foreground="#F38BA8" Margin="0,14,0,0" TextWrapping="Wrap" Visibility="Collapsed"/>
          </StackPanel>
        </ScrollViewer>
        <DockPanel Grid.Row="2" LastChildFill="False">
          <Button x:Name="BtnDoctor" DockPanel.Dock="Left" Style="{StaticResource Btn}" Content="Sólo diagnosticar"/>
          <Button x:Name="BtnCheck" DockPanel.Dock="Left" Style="{StaticResource Btn}" Content="Buscar actualizaciones"/>
          <Button x:Name="BtnInstall" DockPanel.Dock="Right" Style="{StaticResource Primary}" Margin="10,0,0,0" Content="Instalar"/>
          <Button x:Name="BtnSimulate" DockPanel.Dock="Right" Style="{StaticResource Btn}" Margin="10,0,0,0" Content="Simular"/>
        </DockPanel>
      </Grid>

      <!-- Página 2: progreso -->
      <Grid x:Name="PageProgress" Visibility="Collapsed">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel>
          <TextBlock x:Name="ProgTitle" FontSize="28" FontWeight="SemiBold" Text="Instalando…"/>
          <TextBlock x:Name="ProgStep" Foreground="#A6ADC8" Margin="0,4,0,0"/>
        </StackPanel>
        <StackPanel Grid.Row="1" Margin="0,18,0,12">
          <ProgressBar x:Name="ProgBar" Height="8" Minimum="0" Maximum="8" Background="#313244" Foreground="#89B4FA" BorderThickness="0"/>
          <DockPanel Margin="0,9,0,0">
            <TextBlock x:Name="ProgElapsed" DockPanel.Dock="Right" Foreground="#6C7086" Margin="12,0,0,0"/>
            <TextBlock x:Name="ProgStatus" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <TextBlock x:Name="ProgHint" Style="{StaticResource Help}" Text="Windows puede pedir permiso de administrador (UAC) para algunas apps: acéptalo. No cierres esta ventana."/>
        </StackPanel>
        <Border Grid.Row="2" Background="#181825" CornerRadius="8" BorderBrush="#313244" BorderThickness="1">
          <TextBox x:Name="LogBox" IsReadOnly="True" Background="Transparent" BorderThickness="0" Padding="12"
                   FontFamily="Cascadia Mono, Consolas" FontSize="12" Foreground="#BAC2DE"
                   VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" TextWrapping="NoWrap"/>
        </Border>
        <DockPanel Grid.Row="3" Margin="0,14,0,0" LastChildFill="False">
          <Button x:Name="BtnCancel" DockPanel.Dock="Right" Style="{StaticResource Btn}" Margin="10,0,0,0" Content="Cancelar"/>
        </DockPanel>
      </Grid>

      <!-- Página de actualizaciones: qué hay nuevo y qué instalar -->
      <Grid x:Name="PageUpdates" Visibility="Collapsed">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel>
          <TextBlock x:Name="UpdTitle" FontSize="28" FontWeight="SemiBold"/>
          <TextBlock x:Name="UpdHelp" Style="{StaticResource Help}" FontSize="13.5"/>
          <TextBlock x:Name="UpdError" Foreground="#F9E2AF" Margin="0,12,0,0" TextWrapping="Wrap" Visibility="Collapsed"/>
        </StackPanel>
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="0,10,0,10">
          <StackPanel x:Name="UpdatesPanel" Margin="0,0,14,0"/>
        </ScrollViewer>
        <DockPanel Grid.Row="2" LastChildFill="False">
          <Button x:Name="BtnUpdHome" DockPanel.Dock="Left" Style="{StaticResource Btn}" Content="← Inicio"/>
          <Button x:Name="BtnUpdAll" DockPanel.Dock="Left" Style="{StaticResource Btn}" Content="Marcar o desmarcar todo"/>
          <Button x:Name="BtnUpgrade" DockPanel.Dock="Right" Style="{StaticResource Primary}" Margin="10,0,0,0" Content="Actualizar"/>
        </DockPanel>
      </Grid>

      <!-- Página 3: resultado -->
      <Grid x:Name="PageResult" Visibility="Collapsed">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <Border x:Name="Banner" CornerRadius="10" Padding="20,16">
          <StackPanel>
            <TextBlock x:Name="BannerTitle" FontSize="22" FontWeight="SemiBold" Foreground="#11111B"/>
            <TextBlock x:Name="BannerText" Foreground="#11111B" Margin="0,4,0,0" TextWrapping="Wrap"/>
          </StackPanel>
        </Border>
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Margin="0,14,0,12">
          <StackPanel x:Name="ResultsPanel" Margin="0,0,14,0"/>
        </ScrollViewer>
        <StackPanel Grid.Row="2">
        <Button x:Name="BtnRestore" Style="{StaticResource Btn}" HorizontalAlignment="Left" Margin="0,0,0,10" Content="Volver a las versiones anteriores"/>
        <WrapPanel>
          <Button x:Name="BtnHome" Style="{StaticResource Btn}" Content="← Inicio"/>
          <Button x:Name="BtnRedoctor" Style="{StaticResource Btn}" Content="Volver a diagnosticar"/>
          <Button x:Name="BtnOpenLog" Style="{StaticResource Btn}" Content="Abrir log"/>
          <Button x:Name="BtnManual" Style="{StaticResource Btn}" Content="Manual"/>
          <Button x:Name="BtnClaude" Style="{StaticResource Primary}" Content="Pedir ayuda a Claude"/>
        </WrapPanel>
        </StackPanel>
      </Grid>
    </Grid>
  </Grid>
</Window>
'@

$Window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
    if ($n) { $ui[$n] = $Window.FindName($n) }
}

# ---------------------------------------------------------------- Utilidades
$Colors = @{ Bg = '#11111B'; Panel = '#1E1E2E'; Text = '#CDD6F4'; Muted = '#A6ADC8'; Dim = '#6C7086'
             Accent = '#89B4FA'; Green = '#A6E3A1'; Amber = '#F9E2AF'; Red = '#F38BA8' }
$BrushConv = New-Object Windows.Media.BrushConverter
function Get-Brush([string]$Hex) { $BrushConv.ConvertFromString($Hex) }

function Update-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}
function Get-Shell {
    Update-Path
    $p = Get-Command pwsh -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p) { return $p.Source }
    return (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe')
}
function Test-Cmd([string]$Name) { [bool](Get-Command $Name -ErrorAction SilentlyContinue) }
function Show-Page([string]$Name) {
    foreach ($p in 'PageConfig', 'PageProgress', 'PageUpdates', 'PageResult') {
        $ui[$p].Visibility = if ($p -eq $Name) { 'Visible' } else { 'Collapsed' }
    }
}

# ---------------------------------------------------------------- Pasos (barra lateral)
$StepTitles = 'Detectar sistema', 'Gestor de paquetes', 'Paquetes del sistema', 'CLIs y lenguajes (mise)',
              'Dotfiles (chezmoi)', 'Claude Code', 'Vault de Obsidian', 'Diagnóstico'
$UpdateTitles = 'Buscar actualizaciones', 'Elegir qué actualizar', 'CLIs y lenguajes (mise)', 'Apps (winget)', 'Diagnóstico'
$RestoreTitles = 'Volver a las versiones anteriores', 'Diagnóstico'
$StepStyle = @{
    pending = @('○', $Colors.Dim);   running = @('◐', $Colors.Accent); ok   = @('✔', $Colors.Green)
    warn    = @('!', $Colors.Amber); fail    = @('✖', $Colors.Red);    skip = @('–', $Colors.Dim)
}
$Steps = @()
# Cambia la lista de pasos. $Offset: pasos previos que no numera la salida del script ([n/m]).
function Set-Steps([string[]]$Titles, [int]$Offset = 0) {
  $script:StepOffset = $Offset; $script:Steps = @(); $script:Cur = -1
  $ui.StepsPanel.Children.Clear()
  foreach ($t in $Titles) {
    $row = New-Object Windows.Controls.Grid
    $row.Margin = '0,7,0,7'
    [void]$row.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 28 }))
    [void]$row.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $icon = New-Object Windows.Controls.TextBlock -Property @{ FontSize = 15; VerticalAlignment = 'Center' }
    $label = New-Object Windows.Controls.TextBlock -Property @{ Text = $t; VerticalAlignment = 'Center'; TextWrapping = 'Wrap' }
    [Windows.Controls.Grid]::SetColumn($label, 1)
    [void]$row.Children.Add($icon); [void]$row.Children.Add($label)
    [void]$ui.StepsPanel.Children.Add($row)
    $script:Steps += [pscustomobject]@{ Icon = $icon; Label = $label; State = '' }
  }
  Reset-Steps
}
function Set-StepState([int]$i, [string]$State) {
    if ($i -lt 0 -or $i -ge $Steps.Count) { return }
    $s = $Steps[$i]; $s.State = $State
    $s.Icon.Text = $StepStyle[$State][0]
    $s.Icon.Foreground = Get-Brush $StepStyle[$State][1]
    $s.Label.Foreground = Get-Brush $(if ($State -eq 'pending' -or $State -eq 'skip') { $Colors.Dim } else { $Colors.Text })
    $s.Label.FontWeight = if ($State -eq 'running') { 'SemiBold' } else { 'Normal' }
}
function Reset-Steps { for ($i = 0; $i -lt $Steps.Count; $i++) { Set-StepState $i 'pending' } }
Set-Steps $StepTitles

# ---------------------------------------------------------------- Ejecutar procesos sin bloquear la ventana
# Se leen stdout/stderr con ReadLineAsync y se consultan desde un DispatcherTimer (hilo de la interfaz).
$script:Run = $null
$script:Cur = -1; $script:Mode = ''; $script:LogFile = $null; $script:Stopwatch = $null
function Start-Child([string]$File, [string[]]$Arguments, [hashtable]$Env, [scriptblock]$OnLine, [scriptblock]$OnExit) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $File
    $psi.Arguments = ($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
    $psi.WorkingDirectory = $Repo
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardInput = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8; $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $psi.EnvironmentVariables['DEV_ENV_GUI'] = '1'           # el bootstrap pone la consola en UTF-8
    $psi.EnvironmentVariables['GIT_TERMINAL_PROMPT'] = '0'   # que git no se quede esperando una contraseña
    if ($Env) { foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = [string]$Env[$k] } }
    $p = [Diagnostics.Process]::Start($psi)
    $p.StandardInput.Close()                                 # cualquier pregunta recibe EOF en vez de colgarse
    $script:Run = @{ Proc = $p; Out = $p.StandardOutput; Err = $p.StandardError
                     OutTask = $p.StandardOutput.ReadLineAsync(); ErrTask = $p.StandardError.ReadLineAsync()
                     OutDone = $false; ErrDone = $false; OnLine = $OnLine; OnExit = $OnExit }
}
function Update-Child {
    $r = $script:Run
    if (-not $r) { return }
    foreach ($k in 'Out', 'Err') {
        $budget = 300
        while (-not $r["${k}Done"] -and $r["${k}Task"].IsCompleted -and $budget-- -gt 0) {
            $line = $r["${k}Task"].Result
            if ($null -eq $line) { $r["${k}Done"] = $true; break }
            & $r.OnLine $line
            $r["${k}Task"] = $r[$k].ReadLineAsync()
        }
    }
    if ($r.OutDone -and $r.ErrDone -and $r.Proc.HasExited) {
        $script:Run = $null
        & $r.OnExit $r.Proc.ExitCode
    }
}
function Stop-Child {
    $r = $script:Run
    if ($r -and -not $r.Proc.HasExited) {
        # /T: también los procesos hijos (pwsh relanzado, winget, mise…)
        Start-Process -FilePath taskkill.exe -ArgumentList '/PID', $r.Proc.Id, '/T', '/F' -WindowStyle Hidden -Wait
    }
}

# ---------------------------------------------------------------- Formulario
$script:Locked = Test-Path $ChezmoiCfg
function Get-GitConfig([string]$Key) {
    if (-not (Test-Cmd git)) { return '' }
    try { return [string](& git config --global $Key 2>$null) } catch { return '' }
}
function Initialize-Form {
    $data = $null
    if ($script:Locked -and (Test-Cmd chezmoi)) {
        try { $data = (& chezmoi data --format json 2>$null) -join "`n" | ConvertFrom-Json } catch { }
    }
    if ($data) {
        $ui.TxtName.Text = $data.name; $ui.TxtEmail.Text = $data.email
        $ui.TxtVault.Text = $data.vault; $ui.TxtVaultRepo.Text = $data.vault_repo
    } else {
        $ui.TxtName.Text = Get-GitConfig 'user.name'; $ui.TxtEmail.Text = Get-GitConfig 'user.email'
        $ui.TxtVault.Text = Join-Path $HOME 'obsidian-vault'; $ui.TxtVaultRepo.Text = ''
    }
    if ($script:Locked) {
        foreach ($c in 'TxtName', 'TxtEmail', 'TxtVault', 'TxtVaultRepo', 'BtnBrowse') { $ui[$c].IsEnabled = $false }
        $ui.SavedNoteText.Text = "Esta máquina ya tiene configuración guardada y se conservará. Para cambiarla, edita la sección [data] de $ChezmoiCfg."
        $ui.SavedNote.Visibility = 'Visible'
    }
    $ui.SideFooter.Text = "Repo: $Repo"
    $ui.BtnCheck.IsEnabled = Test-Cmd mise   # sin instalar aún no hay nada que actualizar
    Update-ProfileHelp
}
function Update-ProfileHelp {
    $ui.ProfileHelp.Text = if ($ui.RbMinimal.IsChecked) { 'Sólo lo esencial: git, gh, mise, chezmoi, CLIs, Herdr, WezTerm, Obsidian y VS Code.' }
        elseif ($ui.RbFull.IsChecked) { 'Todo lo normal + opcionales: Ollama, Podman y herramientas extra de mise.' }
        else { 'Lo recomendado: lo esencial + utilidades extra (btop).' }
}
function Test-Form {
    $err = @()
    if (-not $script:Locked) {
        if (-not $ui.TxtName.Text.Trim()) { $err += 'Escribe tu nombre.' }
        if ($ui.TxtEmail.Text.Trim() -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $err += 'Escribe un email válido.' }
        if (-not $ui.TxtVault.Text.Trim()) { $err += 'Elige la carpeta del vault.' }
        $u = $ui.TxtVaultRepo.Text.Trim()
        if ($u -and $u -notmatch '^(https://|git@|ssh://)') { $err += 'La URL del vault debe empezar por https:// o git@.' }
    }
    $ui.FormError.Text = $err -join '  '
    $ui.FormError.Visibility = if ($err) { 'Visible' } else { 'Collapsed' }
    return (-not $err)
}

# ---------------------------------------------------------------- Bootstrap
$Esc = [char]27
function Add-Log([string]$Text) {
    $ui.LogBox.AppendText($Text + "`r`n")
    $ui.LogBox.ScrollToEnd()
}
function Close-Step {
    if ($script:Cur -ge 0 -and $Steps[$script:Cur].State -eq 'running') { Set-StepState $script:Cur $script:CurFlag }
}
$OnBootstrapLine = {
    param($line)
    $l = ($line -replace "$Esc\[[0-9;?]*[A-Za-z]", '').TrimEnd()
    if (-not $l.Trim() -or $l -match '^\s*[-\\|/]\s*$' -or $l -match '[█▒]') { return }   # spinners/barras de winget
    Add-Log $l
    if ($l -match '==> \[(\d+)/(\d+)\]\s+(.+)$') {
        Close-Step
        $n = [int]$matches[1]
        $script:Cur = $script:StepOffset + $n - 1; $script:CurFlag = 'ok'
        $ui.ProgBar.Maximum = [int]$matches[2]
        Set-StepState $script:Cur 'running'
        $ui.ProgStep.Text = "Paso $n de $($matches[2]) · $($matches[3])"
        $ui.ProgBar.Value = $n - 1
        if (($n -eq 5 -or $script:Mode -eq 'upgrade') -and $env:DEV_ENV_GUI_SHOT -and -not $script:ShotProgress) {
            $script:ShotProgress = $true
            $null = $Window.Dispatcher.BeginInvoke([Action] { Save-Shot 'progress' }, [Windows.Threading.DispatcherPriority]::ContextIdle)
        }
        return
    }
    if ($l -match '^==> Pasos manuales') { Close-Step; $ui.ProgBar.Value = $ui.ProgBar.Maximum; return }
    if (-not $script:LogFile -and $l -match 'Log:\s+(\S.*\.log)\s*$') { $script:LogFile = $matches[1] }
    if ($l -match '^\s*✖') { $script:CurFlag = 'fail' }
    elseif ($l -match '^\s*!\s' -and $script:CurFlag -ne 'fail') { $script:CurFlag = 'warn' }
    $ui.ProgStatus.Text = $l.Trim()
}
$OnBootstrapExit = {
    param($code)
    Close-Step
    $script:RunExit = $code
    if ($code -ne 0) {
        if ($script:Cur -ge 0 -and $Steps[$script:Cur].State -ne 'fail') { Set-StepState $script:Cur 'fail' }
        for ($i = $script:Cur + 1; $i -lt $Steps.Count; $i++) { Set-StepState $i 'skip' }
    }
    Start-Doctor
}
# Deja la página de progreso lista para una ejecución nueva.
function Show-Progress([string]$Title, [bool]$ShowHint) {
    $script:CurFlag = 'ok'; $script:LogFile = $null; $script:RunExit = 0; $script:Cancelled = $false
    $ui.LogBox.Clear(); $ui.ProgBar.Value = 0; $ui.ProgBar.IsIndeterminate = $false
    $ui.ProgTitle.Text = $Title; $ui.ProgStep.Text = 'Preparando…'; $ui.ProgStatus.Text = ''
    $ui.ProgHint.Visibility = if ($ShowHint) { 'Visible' } else { 'Collapsed' }
    $ui.BtnCancel.IsEnabled = $true
    Show-Page 'PageProgress'
}
function Start-Bootstrap([bool]$DryRun) {
    if (-not (Test-Form)) { return }
    $script:Mode = if ($DryRun) { 'simulate' } else { 'install' }
    Set-Steps $StepTitles
    Show-Progress $(if ($DryRun) { 'Simulando… (no se cambia nada)' } else { 'Instalando tu entorno…' }) (-not $DryRun)

    $argv = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo 'bootstrap.ps1'), '-Yes')
    if ($DryRun) { $argv += '-DryRun' }
    if ($ui.RbMinimal.IsChecked) { $argv += '-Minimal' } elseif ($ui.RbFull.IsChecked) { $argv += '-Full' }
    if ($ui.ChkSkipGui.IsChecked) { $argv += '-SkipGui' }
    $envVars = @{}
    if (-not $script:Locked) {
        $envVars = @{ DEV_ENV_GIT_NAME = $ui.TxtName.Text.Trim(); DEV_ENV_GIT_EMAIL = $ui.TxtEmail.Text.Trim()
                      DEV_ENV_VAULT = $ui.TxtVault.Text.Trim(); DEV_ENV_VAULT_REPO = $ui.TxtVaultRepo.Text.Trim() }
    }
    $script:Stopwatch = [Diagnostics.Stopwatch]::StartNew()
    Add-Log "> bootstrap.ps1 $(($argv | Select-Object -Skip 5) -join ' ')"
    Start-Child (Get-Shell) $argv $envVars $OnBootstrapLine $OnBootstrapExit
}

# ---------------------------------------------------------------- Actualizaciones
# Buscar (bootstrap.ps1 -Mode check -Json) → elegir → instalar (-Mode upgrade -Only …) → doctor. Deshacer: -Mode restore.
$script:UpdChecks = @()
$OnCheckExit = {
    param($code)
    $script:Stopwatch.Stop()
    if ($script:Cancelled) { Set-Steps $StepTitles; Show-Page 'PageConfig'; return }
    $r = $null
    # El JSON es la última línea; antes puede haber avisos del arranque.
    try { $r = @($script:ChkOut.ToString() -split '\r?\n' | Where-Object { $_ -match '^\{' })[-1] | ConvertFrom-Json } catch { }
    Show-Updates $r
}
function Start-Check {
    Set-Steps $UpdateTitles 2
    $script:Mode = 'check'
    Show-Progress 'Buscando actualizaciones…' $false
    $ui.ProgStep.Text = 'Consultando mise y winget. Todavía no se instala nada.'
    $ui.ProgBar.IsIndeterminate = $true
    $script:Cur = 0; Set-StepState 0 'running'
    $script:Stopwatch = [Diagnostics.Stopwatch]::StartNew()
    $script:ChkOut = New-Object Text.StringBuilder
    Start-Child (Get-Shell) @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo 'bootstrap.ps1'), '-Mode', 'check', '-Json') @{} { param($line) [void]$script:ChkOut.AppendLine($line) } $OnCheckExit
}
function Get-SelectedUpdates { @($script:UpdChecks | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag }) }
function Update-UpgradeButton {
    $n = @(Get-SelectedUpdates).Count
    $ui.BtnUpgrade.Content = if ($n) { "Actualizar ($n)" } else { 'Actualizar' }
    $ui.BtnUpgrade.IsEnabled = $n -gt 0
}
function Show-Updates($Result) {
    $panel = $ui.UpdatesPanel
    $panel.Children.Clear(); $script:UpdChecks = @()
    $items = @(); $errors = @('No se pudo leer el resultado. Ejecuta .\bootstrap.ps1 -Mode check en una terminal para ver el detalle.')
    if ($Result) { $items = @($Result.items | Where-Object { $_ }); $errors = @($Result.errors | Where-Object { $_ }) }
    Set-StepState 0 $(if ($errors.Count) { 'warn' } else { 'ok' })
    $script:Cur = -1

    $ui.UpdTitle.Text = if ($items.Count -eq 1) { 'Hay 1 actualización' } elseif ($items.Count) { "Hay $($items.Count) actualizaciones" }
        elseif ($errors.Count) { 'No se pudo comprobar' } else { 'Todo está al día' }
    $ui.UpdHelp.Text = if ($items.Count) { 'Marca lo que quieras instalar. Sólo aparece lo que gestiona dev-env; Claude Code y Herdr se actualizan solos.' }
        elseif ($errors.Count) { 'Corrige el problema y vuelve a buscar desde Inicio.' } else { 'No hay versiones nuevas de lo que gestiona dev-env. Claude Code y Herdr se actualizan solos.' }
    $ui.UpdError.Text = $(if ($items.Count) { 'La lista puede estar incompleta: ' } else { '' }) + ($errors -join '  ')
    $ui.UpdError.Visibility = if ($errors.Count) { 'Visible' } else { 'Collapsed' }

    foreach ($g in @(@('mise', 'CLIs y lenguajes (mise)', 'Se guardan las versiones actuales por si quieres volver atrás.'),
                     @('winget', 'Apps (winget)', 'Windows puede pedir permiso. Guarda tu trabajo: alguna app puede cerrarse.'))) {
        $group = @($items | Where-Object { $_.kind -eq $g[0] })
        if (-not $group.Count) { continue }
        $hdr = New-Text $g[1] $Colors.Text 15 'SemiBold'; $hdr.Margin = '0,14,0,2'
        $sub = New-Text $g[2] $Colors.Muted 12.5; $sub.Margin = '0,0,0,8'
        [void]$panel.Children.Add($hdr); [void]$panel.Children.Add($sub)
        foreach ($u in $group) {
            $row = New-Object Windows.Controls.DockPanel
            $ver = New-Text "$($u.current)  →  $($u.latest)" $Colors.Accent 13
            [Windows.Controls.DockPanel]::SetDock($ver, 'Right')
            [void]$row.Children.Add($ver)
            $chk = New-Object Windows.Controls.CheckBox -Property @{ Content = [string]$u.name; Tag = [string]$u.id; IsChecked = $true; Margin = '0' }
            $chk.Add_Click({ Update-UpgradeButton })
            [void]$row.Children.Add($chk)
            $script:UpdChecks += $chk
            [void]$panel.Children.Add((New-Object Windows.Controls.Border -Property @{
                Background = (Get-Brush $Colors.Panel); CornerRadius = 8; Margin = '0,0,0,6'; Padding = '14,10'; Child = $row }))
        }
    }
    $ui.BtnUpdAll.Visibility = if ($items.Count) { 'Visible' } else { 'Collapsed' }
    $ui.BtnUpgrade.Visibility = $ui.BtnUpdAll.Visibility
    Update-UpgradeButton
    if ($items.Count) { Set-StepState 1 'running' }
    Show-Page 'PageUpdates'
    if ($env:DEV_ENV_GUI_SHOT) {
        $null = $Window.Dispatcher.BeginInvoke([Action] {
            Save-Shot 'updates'
            if ($env:DEV_ENV_GUI_ACTION -eq 'upgrade' -and $script:UpdChecks.Count) { Start-Upgrade $true } else { $Window.Close() }
        }, [Windows.Threading.DispatcherPriority]::ContextIdle)
    }
}
function Start-Upgrade([bool]$DryRun) {
    $ids = @(Get-SelectedUpdates)
    if (-not $ids.Count) { return }
    Set-StepState 1 'ok'
    $script:Mode = 'upgrade'
    Show-Progress $(if ($DryRun) { 'Simulando la actualización…' } else { 'Actualizando…' }) (-not $DryRun)
    $argv = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo 'bootstrap.ps1'), '-Mode', 'upgrade', '-Only', ($ids -join ','))
    if ($DryRun) { $argv += '-DryRun' }
    $script:Stopwatch = [Diagnostics.Stopwatch]::StartNew()
    Start-Child (Get-Shell) $argv @{} $OnBootstrapLine $OnBootstrapExit
}
function Start-Restore {
    Set-Steps $RestoreTitles
    $script:Mode = 'restore'
    Show-Progress 'Volviendo a las versiones anteriores…' $false
    $script:Stopwatch = [Diagnostics.Stopwatch]::StartNew()
    Start-Child (Get-Shell) @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo 'bootstrap.ps1'), '-Mode', 'restore') @{} $OnBootstrapLine $OnBootstrapExit
}
# ¿Se puede deshacer la última actualización de mise? (mismas condiciones que Restore-Updates en lib\updates.ps1)
function Test-CanRestore {
    $h = @{}
    foreach ($f in @(@('now', (Join-Path $Repo 'mise.toml')), @('before', (Join-Path $HOME '.dev-env\mise-previous\before.toml')), @('after', (Join-Path $HOME '.dev-env\mise-previous\after.toml')))) {
        if (-not (Test-Path $f[1])) { return $false }
        # Sin Get-FileHash: abierto desde pwsh 7, PowerShell 5.1 hereda su PSModulePath y no lo encuentra.
        $h[$f[0]] = [IO.File]::ReadAllText($f[1])
    }
    return ($h.now -eq $h.after -and $h.now -ne $h.before)
}
function Test-MiseTomlChanged {
    if (-not (Test-Cmd git)) { return $false }
    try { return [bool](& git -C $Repo status --porcelain mise.toml 2>$null) } catch { return $false }
}

# ---------------------------------------------------------------- Doctor
$OnDoctorLine = { param($line) [void]$script:DocOut.AppendLine($line) }
$OnDoctorExit = {
    param($code)
    $doc = $null
    try { $doc = $script:DocOut.ToString() | ConvertFrom-Json } catch { }
    if ($script:Mode -ne 'doctor' -and $script:RunExit -eq 0 -and -not $script:Cancelled) {
        $fails = if ($doc) { [int]$doc.summary.fail } else { 1 }
        $warns = if ($doc) { [int]$doc.summary.warn } else { 0 }
        Set-StepState ($Steps.Count - 1) $(if ($fails) { 'fail' } elseif ($warns) { 'warn' } else { 'ok' })
    }
    if ($script:Stopwatch) { $script:Stopwatch.Stop() }
    Show-Results $doc
}
function Start-Doctor {
    $ui.ProgTitle.Text = 'Revisando el resultado…'
    $ui.ProgStep.Text = 'Ejecutando el diagnóstico (doctor)'
    $ui.ProgStatus.Text = ''
    $ui.ProgBar.IsIndeterminate = $true
    $ui.BtnCancel.IsEnabled = $false
    $script:DocOut = New-Object Text.StringBuilder
    Start-Child (Get-Shell) @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo 'doctor.ps1'), '-Json') @{} $OnDoctorLine $OnDoctorExit
}
function Start-DoctorOnly {
    $script:Mode = 'doctor'; $script:RunExit = 0; $script:Cancelled = $false; $script:Stopwatch = $null
    $ui.LogBox.Clear()
    $ui.ProgHint.Visibility = 'Collapsed'
    Show-Page 'PageProgress'
    Start-Doctor
}

# ---------------------------------------------------------------- Resultados
function New-Text([string]$Text, [string]$Color, [double]$Size = 14, [string]$Weight = 'Normal') {
    New-Object Windows.Controls.TextBlock -Property @{
        Text = $Text; Foreground = (Get-Brush $Color); FontSize = $Size; FontWeight = $Weight; TextWrapping = 'Wrap' }
}
function New-Card($Item) {
    $lvl = [string]$Item.level
    $style = @{ ok = @('✔', $Colors.Green); warn = @('!', $Colors.Amber); fail = @('✖', $Colors.Red) }[$lvl]
    $card = New-Object Windows.Controls.Border -Property @{
        Background = (Get-Brush $Colors.Panel); CornerRadius = 8; Margin = '0,0,0,6'
        Padding = $(if ($lvl -eq 'ok') { '14,7' } else { '14,11' }) }
    if ($lvl -ne 'ok') { $card.BorderBrush = Get-Brush $style[1]; $card.BorderThickness = '3,0,0,0' }
    $g = New-Object Windows.Controls.Grid
    [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 26 }))
    [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = [Windows.GridLength]::Auto }))
    $icon = New-Text $style[0] $style[1] 15 'Bold'
    $body = New-Object Windows.Controls.StackPanel
    [void]$body.Children.Add((New-Text $Item.message $(if ($lvl -eq 'ok') { $Colors.Muted } else { $Colors.Text }) $(if ($lvl -eq 'ok') { 13 } else { 14 })))
    if ($Item.fix -and $lvl -ne 'ok') {
        $fix = New-Text ($(if ($Item.label) { $Item.label } else { 'Cómo arreglarlo: ' }) + $Item.fix) $Colors.Muted 12.5
        $fix.Margin = '0,4,0,0'
        [void]$body.Children.Add($fix)
        $copy = New-Object Windows.Controls.Button -Property @{ Content = 'Copiar'; Padding = '10,4'; Margin = '10,0,0,0'; VerticalAlignment = 'Top' }
        $copy.Style = $Window.FindResource('Btn')
        $copy.Tag = [string]$Item.fix
        $copy.Add_Click({ param($s) [Windows.Clipboard]::SetText($s.Tag); $s.Content = 'Copiado ✔' })
        [Windows.Controls.Grid]::SetColumn($copy, 2); [void]$g.Children.Add($copy)
    }
    [Windows.Controls.Grid]::SetColumn($body, 1)
    [void]$g.Children.Add($icon); [void]$g.Children.Add($body)
    $card.Child = $g
    return $card
}
function Set-Banner([string]$Color, [string]$Title, [string]$Text) {
    $ui.Banner.Background = Get-Brush $Color; $ui.BannerTitle.Text = $Title; $ui.BannerText.Text = $Text
}
function Show-Results($Doc) {
    $panel = $ui.ResultsPanel
    $panel.Children.Clear()
    $elapsed = if ($script:Stopwatch) { ' · ' + $script:Stopwatch.Elapsed.ToString('mm\:ss') } else { '' }
    $f = 0; $w = 0
    if ($Doc) { $f = [int]$Doc.summary.fail; $w = [int]$Doc.summary.warn }
    $failedStep = if ($script:Cur -ge 0) { $Steps[$script:Cur].Label.Text } else { 'inicio' }

    if ($script:Cancelled) {
        Set-Banner $Colors.Amber 'Cancelado' "Lo ya instalado se queda; puedes volver a ejecutar cuando quieras y seguirá donde lo dejó.$elapsed"
    } elseif ($script:RunExit -ne 0 -and $script:Mode -in 'upgrade', 'restore') {
        Set-Banner $Colors.Red 'No todo se pudo actualizar' "Abre el log para ver qué falló. Abajo tienes el diagnóstico; también puedes pedir ayuda a Claude.$elapsed"
    } elseif ($script:RunExit -ne 0) {
        Set-Banner $Colors.Red 'La instalación se detuvo con un error' "Falló en el paso «$failedStep». Abajo tienes el diagnóstico y qué hacer; el log tiene el detalle, o pide ayuda a Claude.$elapsed"
    } else {
        $prefix = switch ($script:Mode) { 'simulate' { 'Simulación terminada · ' } 'doctor' { '' } default { '' } }
        $what = if ($script:Mode -eq 'simulate') { 'No se cambió nada. Este es el estado actual de la máquina.' } else { '' }
        if (-not $Doc) { Set-Banner $Colors.Red "${prefix}No se pudo leer el diagnóstico" 'Ejecuta doctor.ps1 en una terminal para ver el detalle.' }
        elseif ($f) { Set-Banner $Colors.Red "${prefix}Hay $f problema(s) por resolver" "$what Revisa las tarjetas en rojo: cada una dice cómo arreglarlo.$elapsed" }
        elseif ($w) { Set-Banner $Colors.Amber "${prefix}Listo, con $w aviso(s)" "$what Nada grave: revisa las recomendaciones en amarillo.$elapsed" }
        else { Set-Banner $Colors.Green "${prefix}¡Todo listo!" "$what Todas las comprobaciones pasaron.$elapsed" }
    }

    if ($script:Mode -in 'upgrade', 'restore' -and (Test-MiseTomlChanged)) {
        [void]$panel.Children.Add((New-Card ([pscustomobject]@{
            level = 'warn'; message = 'Las versiones de mise.toml han cambiado. Súbelas a GitHub para que tus otros equipos las reciban.'
            label = 'Cuando compruebes que todo va bien: '
            fix = "git -C `"$Repo`" commit -m `"Actualizar versiones de mise`" -- mise.toml; git -C `"$Repo`" push" })))
    }
    if ($Doc) {
        # 1) Lo que necesita atención, arriba y con su recomendación.
        $todo = @($Doc.items | Where-Object { $_.level -eq 'fail' }) + @($Doc.items | Where-Object { $_.level -eq 'warn' })
        if ($todo.Count) {
            $hdr = New-Text "Necesita atención ($($todo.Count))" $Colors.Text 16 'SemiBold'
            $hdr.Margin = '0,4,0,8'
            [void]$panel.Children.Add($hdr)
            foreach ($it in $todo) { [void]$panel.Children.Add((New-Card $it)) }
            $hdr = New-Text 'Detalle por capa' $Colors.Muted 13 'SemiBold'
            $hdr.Margin = '0,16,0,0'
            [void]$panel.Children.Add($hdr)
        }
        # 2) Detalle por capa (lo que está bien, compacto).
        $sections = @($Doc.items | ForEach-Object { $_.section } | Select-Object -Unique)
        foreach ($sec in $sections) {
            $items = @($Doc.items | Where-Object { $_.section -eq $sec })
            $bad = @($items | Where-Object { $_.level -ne 'ok' }).Count
            $hdr = New-Text ($sec + $(if ($bad) { "  ·  $bad por revisar (arriba)" } else { '  ·  todo bien' })) $(if ($bad) { $Colors.Text } else { $Colors.Muted }) 15 'SemiBold'
            $hdr.Margin = '0,14,0,8'
            [void]$panel.Children.Add($hdr)
            # Primero lo que necesita atención.
            foreach ($it in @($items | Where-Object { $_.level -eq 'ok' })) {
                [void]$panel.Children.Add((New-Card $it))
            }
        }
    } else {
        [void]$panel.Children.Add((New-Text ("Salida del diagnóstico:`n" + $script:DocOut.ToString()) $Colors.Muted 12))
    }

    if ($script:Mode -eq 'install' -and $script:RunExit -eq 0 -and -not $script:Cancelled) {
        $hdr = New-Text 'Pasos manuales (una sola vez)' $Colors.Text 15 'SemiBold'
        $hdr.Margin = '0,18,0,8'
        [void]$panel.Children.Add($hdr)
        foreach ($t in @('Abre una terminal nueva (para que se carguen el PATH y el perfil)'
                         'gh auth login'
                         'claude   (iniciar sesión, si no lo has hecho)'
                         'Obsidian → Abrir carpeta como vault → la carpeta del vault'
                         'Obsidian → Complementos comunitarios → desactivar modo restringido → instalar "Git" (Vinzent), Tasks, Kanban, Calendar'
                         'Plugin Git → Auto commit-and-sync interval: 10  ·  Pull on startup: activado'
                         'Herdr → ábrelo desde el menú Inicio y ejecuta claude dentro')) {
            [void]$panel.Children.Add((New-Object Windows.Controls.CheckBox -Property @{ Content = $t }))
        }
    }
    $ui.BtnRestore.Visibility = if ($script:Mode -in 'upgrade', 'doctor' -and (Test-CanRestore)) { 'Visible' } else { 'Collapsed' }
    $ui.BtnOpenLog.IsEnabled = [bool]($script:LogFile -and (Test-Path $script:LogFile))
    Show-Page 'PageResult'
    Complete-SelfTest
}

# ---------------------------------------------------------------- Autoprueba (sólo para desarrollo)
# DEV_ENV_GUI_SHOT=<carpeta> guarda capturas PNG de cada pantalla y cierra la ventana al terminar.
# DEV_ENV_GUI_ACTION=doctor|simulate|check|upgrade elige qué ejecutar (upgrade, sólo simulado). Lo usan los agentes para revisar la interfaz.
function Save-Shot([string]$Name) {
    if (-not $env:DEV_ENV_GUI_SHOT) { return }
    $Window.UpdateLayout()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$Window.ActualWidth), ([int]$Window.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($Window)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create((Join-Path $env:DEV_ENV_GUI_SHOT "$Name.png"))
    try { $enc.Save($fs) } finally { $fs.Close() }
}
$script:ShotProgress = $false
if ($env:DEV_ENV_GUI_SHOT) {
    $Window.Add_ContentRendered({
        # Máquina nueva (p. ej. el CI): el formulario exige nombre y email. Aquí sólo se simula.
        if (-not $script:Locked) {
            if (-not $ui.TxtName.Text) { $ui.TxtName.Text = 'Prueba' }
            if (-not $ui.TxtEmail.Text) { $ui.TxtEmail.Text = 'prueba@example.com' }
        }
        Save-Shot 'config'
        switch ($env:DEV_ENV_GUI_ACTION) {
            'doctor'   { Start-DoctorOnly }
            'simulate' { Start-Bootstrap $true }
            { $_ -in 'check', 'upgrade' } { Start-Check }
            default    { $Window.Close() }
        }
    })
}
function Complete-SelfTest {
    if (-not $env:DEV_ENV_GUI_SHOT) { return }
    $null = $Window.Dispatcher.BeginInvoke([Action] { Save-Shot 'result'; $Window.Close() }, [Windows.Threading.DispatcherPriority]::ContextIdle)
}

# ---------------------------------------------------------------- Acciones
$ui.RbMinimal.Add_Checked({ Update-ProfileHelp }); $ui.RbNormal.Add_Checked({ Update-ProfileHelp }); $ui.RbFull.Add_Checked({ Update-ProfileHelp })
$ui.BtnBrowse.Add_Click({
    $d = New-Object Windows.Forms.FolderBrowserDialog
    $d.Description = 'Carpeta del vault de Obsidian (puede no existir aún: elige la carpeta padre y añade el nombre)'
    $d.SelectedPath = Split-Path -Parent $ui.TxtVault.Text
    if ($d.ShowDialog() -eq 'OK') { $ui.TxtVault.Text = $d.SelectedPath }
})
$ui.BtnSimulate.Add_Click({ Start-Bootstrap $true })
$ui.BtnInstall.Add_Click({
    $msg = "Se instalarán y configurarán las herramientas del entorno en esta máquina.`n`nWindows puede pedir permiso de administrador para algunas apps. ¿Continuar?"
    if ([Windows.MessageBox]::Show($msg, 'dev-env', 'YesNo', 'Question') -eq 'Yes') { Start-Bootstrap $false }
})
$ui.BtnDoctor.Add_Click({ Start-DoctorOnly })
$ui.BtnCheck.Add_Click({ Start-Check })
$ui.BtnUpdHome.Add_Click({ Set-Steps $StepTitles; Show-Page 'PageConfig' })
$ui.BtnUpdAll.Add_Click({
    $on = @(Get-SelectedUpdates).Count -lt $script:UpdChecks.Count
    foreach ($c in $script:UpdChecks) { $c.IsChecked = $on }
    Update-UpgradeButton
})
$ui.BtnUpgrade.Add_Click({
    $msg = "Se instalarán $(@(Get-SelectedUpdates).Count) actualización(es). Guarda tu trabajo: alguna app puede cerrarse.`n`n¿Continuar?"
    if ([Windows.MessageBox]::Show($msg, 'dev-env', 'YesNo', 'Question') -eq 'Yes') { Start-Upgrade $false }
})
$ui.BtnRestore.Add_Click({
    $msg = "Se volverá a las versiones de mise anteriores a la última actualización. Las apps de winget no cambian.`n`n¿Continuar?"
    if ([Windows.MessageBox]::Show($msg, 'dev-env', 'YesNo', 'Question') -eq 'Yes') { Start-Restore }
})
$ui.BtnRedoctor.Add_Click({ Start-DoctorOnly })
$ui.BtnCancel.Add_Click({
    if ([Windows.MessageBox]::Show('¿Cancelar lo que está en curso? Lo ya instalado se conserva.', 'dev-env', 'YesNo', 'Warning') -eq 'Yes') {
        $script:Cancelled = $true
        Stop-Child
    }
})
$ui.BtnHome.Add_Click({ $script:Locked = Test-Path $ChezmoiCfg; Set-Steps $StepTitles; Initialize-Form; Show-Page 'PageConfig' })
$ui.BtnOpenLog.Add_Click({ if ($script:LogFile) { Start-Process notepad.exe -ArgumentList "`"$($script:LogFile)`"" } })
$ui.BtnManual.Add_Click({
    $url = ''
    if (Test-Cmd git) { try { $url = [string](& git -C $Repo remote get-url origin 2>$null) } catch { } }
    if ($url -match '^https://github\.com/(.+?)(\.git)?$') { Start-Process "https://github.com/$($matches[1])/blob/main/docs/MANUAL.md" }
    else { Start-Process (Join-Path $Repo 'docs\MANUAL.md') }
})
$ui.BtnClaude.Add_Click({
    Update-Path
    $shell = Get-Shell
    if (Test-Cmd claude) {
        # Terminal en la carpeta del repo con Claude Code y la skill de diagnóstico.
        Start-Process -FilePath $shell -WorkingDirectory $Repo -ArgumentList @('-NoExit', '-Command', "Set-Location -LiteralPath '$Repo'; claude '/diagnosticar'")
    } else {
        $q = "Claude Code no está instalado todavía (se instala en el paso 6).`n`n¿Instalarlo ahora en una terminal? Después inicia sesión y escribe /diagnosticar."
        if ([Windows.MessageBox]::Show($q, 'dev-env', 'YesNo', 'Question') -eq 'Yes') {
            Start-Process -FilePath $shell -WorkingDirectory $Repo -ArgumentList @('-NoExit', '-Command', "irm https://claude.ai/install.ps1 | iex; `$env:Path += ';' + `"`$HOME\.local\bin`"; Set-Location -LiteralPath '$Repo'; claude '/diagnosticar'")
        }
    }
})
$Window.Add_Closing({
    param($s, $e)
    if ($script:Run) {
        if ([Windows.MessageBox]::Show('Hay una tarea en curso. ¿Cerrar y detenerla?', 'dev-env', 'YesNo', 'Warning') -ne 'Yes') { $e.Cancel = $true; return }
        Stop-Child
    }
})

# ---------------------------------------------------------------- Temporizador (lectura de procesos, animación, tiempo)
$Spinner = '◐', '◓', '◑', '◒'
$script:Tick = 0
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(100)
$timer.Add_Tick({
    try { Update-Child } catch {
        Add-Log "[instalador] $($_.Exception.Message)"
        if ($env:DEV_ENV_GUI_SHOT) {   # autoprueba: guardar el error y cerrar, en vez de quedarse esperando
            Set-Content (Join-Path $env:DEV_ENV_GUI_SHOT 'error.txt') "$($_.Exception.Message)`r`n$($_.ScriptStackTrace)" -Encoding UTF8
            $script:Run = $null; $Window.Close()
        }
    }
    $script:Tick++
    if ($script:Tick % 3 -eq 0 -and $script:Cur -ge 0 -and $Steps[$script:Cur].State -eq 'running') {
        $Steps[$script:Cur].Icon.Text = $Spinner[[int][math]::Floor($script:Tick / 3) % 4]
    }
    if ($script:Stopwatch -and $script:Stopwatch.IsRunning) { $ui.ProgElapsed.Text = $script:Stopwatch.Elapsed.ToString('mm\:ss') }
})
$timer.Start()

Initialize-Form
[void]$Window.ShowDialog()
$timer.Stop()
