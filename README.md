<div align="center">
  <img src="https://github.com/xantari/SwitchMonitors/blob/main/SwitchMonitorsLogo.png" alt="SwitchMonitors Logo" />
</div>

# SwitchMonitors

A PowerShell script to switch monitor input sources (HDMI/DisplayPort) using DDC/CI commands.

## Overview

This script allows you to programmatically switch all connected monitors between different input sources, functioning as a software-based KVM switch. It uses DDC/CI (Display Data Channel Command Interface) to communicate with monitors and change their input sources.

This is a software-free alternative to NirSoft's ControlMyMonitor command-line tool, which offers similar functionality. While ControlMyMonitor is an excellent utility, it may be blocked by corporate software use policies or security software. This PowerShell script provides the same core monitor input switching capabilities without requiring any external executables, making it ideal for corporate environments with strict software restrictions.

## Use Case: Software-Based KVM Solution

This project is designed to enable a complete software-based KVM (Keyboard, Video, Mouse) solution by combining monitor switching with USB peripheral switching:

**Monitor Switching** (This Repository)
- Uses DDC/CI commands to switch monitor input sources
- Programmatically controls which computer your monitors display
- No physical monitor button pressing required

**USB Peripheral Switching** ([USBPiSwitcher](https://github.com/xantari/USBPiSwitcher))
- Integrates with a Raspberry Pi Zero HTTP API to control a USB switch
- Switches keyboard, mouse, and other USB peripherals between computers
- Controlled via simple HTTP requests to the Pi Zero

**Combined Workflow:**
When you want to switch between computers, a single command can:
1. Switch all monitor inputs to the target computer (using this script)
2. Switch USB peripherals to the target computer (via Pi Zero API call)

This creates a seamless, software-controlled KVM experience without expensive KVM hardware, perfect for multi-PC setups where you want to share monitors and peripherals between work and personal computers, or between desktop and laptop systems.

## 💖 Do You Like This Project?

If you find this project useful and it's helped you automate your monitor switching, please consider supporting it! Your support helps maintain and improve this project.

**Support this project:**

<p align="left">
  <!-- <a href="https://github.com/sponsors/xantari">
    <img src="https://img.shields.io/badge/Sponsor-GitHub%20Sponsors-ea4aaa?style=for-the-badge&logo=github" alt="GitHub Sponsors">
  </a>&nbsp;&nbsp; -->
  <a href="https://www.paypal.com/donate/?hosted_button_id=EPLVCAMK76NUG">
    <img src="https://img.shields.io/badge/PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white" alt="PayPal">
  </a>
</p>

**Other ways to help:**
- ⭐ **Star this repository** - It helps others discover the project
- 🐛 **Report issues** - Help improve the project by reporting bugs
- 🔧 **Contribute** - Submit pull requests with improvements or new features
- 📢 **Share** - Tell others who might find this useful

Every bit of support is appreciated and motivates continued development!

## Platform Support

**⚠️ This script currently only works on Windows-based machines.**

The script uses Windows-specific APIs (dxva2.dll and kernel32.dll) and .NET Windows Forms to interact with monitors.

**For macOS and Linux users:** Similar DDC/CI functionality is available through native command-line tools. See the [Cross-Platform Alternatives](#cross-platform-alternatives) section below.

## Features

- **Toggle Mode**: Automatically switches between HDMI1 and DisplayPort
- **Direct Input Selection**: Explicitly select HDMI or DisplayPort
- **Monitor Discovery**: Scans and lists all connected monitors
- **DDC/CI Verification**: Tests which monitors support DDC/CI commands
- **Input Verification**: Confirms successful input switching
- **Detailed Logging**: Provides comprehensive feedback during operation

## Prerequisites

- Windows operating system
- Monitors must support DDC/CI
- DDC/CI must be enabled in each monitor's OSD (On-Screen Display) settings menu
- PowerShell 5.1 or later

## Usage

### Toggle Between Inputs

```powershell
.\SwitchMonitors.ps1
```

or

```powershell
.\SwitchMonitors.ps1 -Input Toggle
```

This will automatically detect the current input on the first monitor and switch all monitors to the opposite input.

### Switch to Specific Input

Switch to HDMI:

```powershell
.\SwitchMonitors.ps1 -Input HDMI
```

Switch to DisplayPort:

```powershell
.\SwitchMonitors.ps1 -Input DP
```

### List Monitors and Current Status

```powershell
.\SwitchMonitors.ps1 -Input List
```

This displays all connected monitors, their DDC/CI status, and current input values without making any changes.

## Parameters

- **Input** (Optional): Specifies the switching mode
  - `Toggle` (Default): Switches between HDMI1 and DisplayPort automatically
  - `HDMI`: Switches all monitors to HDMI1 (VCP value: 17)
  - `DP`: Switches all monitors to DisplayPort (VCP value: 19)
  - `List`: Lists all monitors and their current status without switching

## How It Works

1. Uses Windows APIs to enumerate all connected displays
2. Opens monitor handles via DDC/CI interface
3. Reads current VCP (Virtual Control Panel) feature 0x60 (input source)
4. Sends SetVCPFeature commands to change input sources
5. Verifies the switch was successful

## VCP Input Source Values

The script uses VCP code 0x60 for input source control. Common values:

- `1`: VGA1
- `3`: DVI1
- `15`: DisplayPort1
- `16`: DisplayPort2
- `17`: HDMI1
- `18`: HDMI2
- `19`: HDMI3 or DisplayPort (monitor-dependent)

## Troubleshooting

### No Monitors with Working DDC/CI Found

If you see this error:

1. **Enable DDC/CI** in each monitor's OSD settings menu
   - Access your monitor's physical menu buttons
   - Look for DDC/CI or DDC settings (often in System or Advanced settings)
   - Enable the option

2. **Run as Administrator** - Some systems may require elevated privileges

   ```powershell
   # Right-click PowerShell and select "Run as Administrator"
   .\SwitchMonitors.ps1
   ```

3. **Restart your computer** after enabling DDC/CI on your monitors

4. **Check cable compatibility** - Some cables may not support DDC/CI properly

### Monitor Exists but Can't Read VCP

If a monitor is detected but DDC/CI doesn't work:

- Verify DDC/CI is enabled in that monitor's settings
- Try a different cable (some low-quality cables may not support DDC/CI)
- Some monitors have buggy DDC/CI implementations; check for firmware updates

### Switch Command Sent but Value Doesn't Match

If you see a warning that the monitor is at a different value than expected:

- The monitor may still be in the process of switching (it can take a second or two)
- Run the script with `-Input List` after a few seconds to verify the final state

## Technical Details

- Uses P/Invoke to call Windows DDC/CI APIs
- Leverages `System.Windows.Forms.Screen` for monitor enumeration
- VCP feature code 0x60 controls input source selection
- Implements proper handle management and cleanup

## Cross-Platform Alternatives

While this PowerShell script is Windows-only, similar DDC/CI functionality is available on other operating systems using command-line tools:

### Linux

**ddcutil** - The standard Linux tool for DDC/CI control:

```bash
# Install
sudo apt install ddcutil   # Debian/Ubuntu
sudo dnf install ddcutil    # Fedora
sudo pacman -S ddcutil      # Arch

# List monitors
ddcutil detect

# Get current input source (VCP code 0x60)
ddcutil getvcp 60

# Set input to HDMI1 (value 17)
ddcutil setvcp 60 17

# Set input to DisplayPort (value 19)
ddcutil setvcp 60 19
```

**Example toggle script for Linux:**

```bash
#!/bin/bash
current=$(ddcutil getvcp 60 --terse | cut -d' ' -f4)
if [ "$current" == "17" ]; then
    ddcutil setvcp 60 19  # Switch to DP
else
    ddcutil setvcp 60 17  # Switch to HDMI
fi
```

### macOS

**ddcctl** or **m1ddc** (for Apple Silicon):

```bash
# Install via Homebrew
brew install ddcctl

# Or for Apple Silicon Macs
brew install m1ddc

# List monitors
ddcctl -d 1

# Set input (syntax varies by tool)
ddcctl -d 1 -i 17  # HDMI1
ddcctl -d 1 -i 19  # DisplayPort
```

### Notes for All Platforms

- DDC/CI must be enabled in your monitor's OSD settings on all platforms
- The VCP codes are standardized (0x60 for input source, values 17/19 for HDMI/DP)
- Not all monitors support DDC/CI; check your monitor's documentation
- Some cables may not support DDC/CI properly; use high-quality cables
