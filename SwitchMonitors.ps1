# Monitor Input Switcher - Switch all monitors between HDMI1 (17) and DisplayPort (19)
param(
    [Parameter(Mandatory=$false)]
    [ValidateSet("HDMI", "DP", "Toggle", "List")]
    [string]$Input = "Toggle"
)

# P/Invoke signatures for DDC/CI
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public class MonitorAPI {
    [DllImport("dxva2.dll", SetLastError = true)]
    public static extern bool SetVCPFeature(
        IntPtr hMonitor, 
        byte bVCPCode, 
        uint dwNewValue
    );

    [DllImport("dxva2.dll", SetLastError = true)]
    public static extern bool GetVCPFeatureAndVCPFeatureReply(
        IntPtr hMonitor, 
        byte bVCPCode, 
        out uint pvct, 
        out uint pdwCurrentValue, 
        out uint pdwMaximumValue
    );

    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern IntPtr CreateFile(
        [MarshalAs(UnmanagedType.LPTStr)] string lpFileName,
        uint dwDesiredAccess,
        uint dwShareMode,
        IntPtr lpSecurityAttributes,
        uint dwCreationDisposition,
        uint dwFlagsAndAttributes,
        IntPtr hTemplateFile
    );

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr hObject);

    public const uint GENERIC_READ = 0x80000000;
    public const uint GENERIC_WRITE = 0x40000000;
    public const uint FILE_SHARE_READ = 0x00000001;
    public const uint FILE_SHARE_WRITE = 0x00000002;
    public const uint OPEN_EXISTING = 3;
}
"@ -ErrorAction SilentlyContinue

# Constants
$VCP_INPUT_SOURCE = 0x60
$HDMI1 = 17
$DISPLAYPORT = 19

# Function to get monitor information
function Get-MonitorInfo {
    param([string]$Path)
    
    $handle = [MonitorAPI]::CreateFile(
        $Path,
        [MonitorAPI]::GENERIC_READ -bor [MonitorAPI]::GENERIC_WRITE,
        [MonitorAPI]::FILE_SHARE_READ -bor [MonitorAPI]::FILE_SHARE_WRITE,
        [IntPtr]::Zero,
        [MonitorAPI]::OPEN_EXISTING,
        0,
        [IntPtr]::Zero
    )
    
    $INVALID_HANDLE = [IntPtr]::new(-1)
    if ($handle -eq $INVALID_HANDLE -or $handle -eq [IntPtr]::Zero) {
        return $null
    }
    
    # Try to read VCP
    $pvct = 0
    $current = 0
    $max = 0
    
    $canReadVCP = [MonitorAPI]::GetVCPFeatureAndVCPFeatureReply($handle, $VCP_INPUT_SOURCE, [ref]$pvct, [ref]$current, [ref]$max)
    
    $info = @{
        Path = $Path
        Handle = $handle
        CanReadVCP = $canReadVCP
        CurrentValue = $current
        MaxValue = $max
    }
    
    return $info
}

# Scan for monitors using System.Windows.Forms
Add-Type -AssemblyName System.Windows.Forms

Write-Host "=== Scanning for Monitors ===" -ForegroundColor Cyan
Write-Host ""

$allMonitors = @()
$screens = [System.Windows.Forms.Screen]::AllScreens

Write-Host "Found $($screens.Count) screen(s) via System.Windows.Forms" -ForegroundColor Cyan
Write-Host ""

foreach ($screen in $screens) {
    $deviceName = $screen.DeviceName
    # Device name is like "\\.\DISPLAY1", we need to add "\Monitor0"
    $path = "$deviceName\Monitor0"
    
    Write-Host "Screen: $deviceName" -ForegroundColor White
    Write-Host "  Primary: $($screen.Primary)" -ForegroundColor Gray
    Write-Host "  Bounds: $($screen.Bounds)" -ForegroundColor Gray
    Write-Host "  Working Area: $($screen.WorkingArea)" -ForegroundColor Gray
    
    $info = Get-MonitorInfo -Path $path
    
    if ($info -ne $null) {
        $allMonitors += $info
        
        if ($info.CanReadVCP) {
            Write-Host "  Path: $path" -ForegroundColor Green
            Write-Host "  DDC/CI: Working" -ForegroundColor Green
            Write-Host "  Current VCP 0x60 value: $($info.CurrentValue) (0x$($info.CurrentValue.ToString('X2')))" -ForegroundColor Green
            
            # Interpret the value
            $interpretation = switch ($info.CurrentValue) {
                1 { "VGA1" }
                3 { "DVI1" }
                15 { "DisplayPort1" }
                16 { "DisplayPort2" }
                17 { "HDMI1" }
                18 { "HDMI2" }
                19 { "HDMI3 or DisplayPort" }
                default { "Unknown" }
            }
            Write-Host "  Interpretation: $interpretation" -ForegroundColor Cyan
        } else {
            Write-Host "  Path: $path" -ForegroundColor Yellow
            Write-Host "  DDC/CI: Not working (monitor exists but can't read VCP)" -ForegroundColor Yellow
        }
    } else {
        Write-Host "  Path: $path" -ForegroundColor Red
        Write-Host "  DDC/CI: Cannot open monitor handle" -ForegroundColor Red
    }
    Write-Host ""
}

$workingMonitors = $allMonitors | Where-Object { $_.CanReadVCP -eq $true }

Write-Host "=== Summary ===" -ForegroundColor Cyan
Write-Host "Total monitors found: $($allMonitors.Count)" -ForegroundColor White
Write-Host "Monitors with working DDC/CI: $($workingMonitors.Count)" -ForegroundColor White
Write-Host ""

if ($workingMonitors.Count -eq 0) {
    Write-Host "ERROR: No monitors with working DDC/CI found!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "1. Enable DDC/CI in each monitor's OSD settings menu" -ForegroundColor Yellow
    Write-Host "2. Try running as Administrator" -ForegroundColor Yellow
    Write-Host "3. Restart your computer after enabling DDC/CI" -ForegroundColor Yellow
    
    # Cleanup
    foreach ($mon in $allMonitors) {
        [MonitorAPI]::CloseHandle($mon.Handle) | Out-Null
    }
    exit
}

# If just listing, exit here
if ($Input -eq "List") {
    foreach ($mon in $allMonitors) {
        [MonitorAPI]::CloseHandle($mon.Handle) | Out-Null
    }
    exit
}

# Determine target input
$targetInput = $null

if ($Input -eq "Toggle") {
    # Read current input from first monitor to determine toggle direction
    $current = $workingMonitors[0].CurrentValue
    Write-Host "First monitor currently at: $current" -ForegroundColor Yellow
    # Toggle: if currently HDMI, switch to DP, otherwise switch to HDMI
    $targetInput = if ($current -eq $HDMI1) { $DISPLAYPORT } else { $HDMI1 }
} elseif ($Input -eq "HDMI") {
    $targetInput = $HDMI1
} elseif ($Input -eq "DP") {
    $targetInput = $DISPLAYPORT
}

$inputName = if ($targetInput -eq $HDMI1) { "HDMI1 (value: $HDMI1)" } else { "DisplayPort (value: $DISPLAYPORT)" }
Write-Host "Switching all monitors to $inputName" -ForegroundColor Green
Write-Host ""

# Switch all monitors
$switchedCount = 0
foreach ($monitor in $workingMonitors) {
    Write-Host "Switching: $($monitor.Path)" -ForegroundColor Gray
    
    if ([MonitorAPI]::SetVCPFeature($monitor.Handle, $VCP_INPUT_SOURCE, $targetInput)) {
        Write-Host "  ✓ Command sent successfully" -ForegroundColor Green
        $switchedCount++
        
        # Wait a bit for monitor to switch
        Start-Sleep -Milliseconds 500
        
        # Verify the switch
        $pvct = 0
        $newValue = 0
        $max = 0
        if ([MonitorAPI]::GetVCPFeatureAndVCPFeatureReply($monitor.Handle, $VCP_INPUT_SOURCE, [ref]$pvct, [ref]$newValue, [ref]$max)) {
            if ($newValue -eq $targetInput) {
                Write-Host "  ✓ Verified: Successfully switched to value $newValue" -ForegroundColor Green
            } else {
                Write-Host "  ⚠ Warning: Command sent but monitor is at value $newValue (expected $targetInput)" -ForegroundColor Yellow
                Write-Host "    Monitor may still be switching..." -ForegroundColor Yellow
            }
        }
    } else {
        $errorCode = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
        Write-Host "  ✗ Failed to send command (Error: $errorCode)" -ForegroundColor Red
    }
    Write-Host ""
}

Write-Host "=== Complete ===" -ForegroundColor Cyan
Write-Host "Successfully switched $switchedCount of $($workingMonitors.Count) monitor(s)" -ForegroundColor Green

# Cleanup
foreach ($mon in $allMonitors) {
    [MonitorAPI]::CloseHandle($mon.Handle) | Out-Null
}