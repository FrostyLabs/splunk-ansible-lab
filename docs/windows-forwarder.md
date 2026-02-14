# Splunk Universal Forwarder - Windows Deployment

Automated deployment of Splunk Universal Forwarder and Sysmon to Windows servers using Ansible.

## Overview

This playbook installs and configures:
- **Splunk Universal Forwarder 9.3.0** - Forwards logs to Splunk SIEM
- **Sysmon** - Advanced system monitoring with SwiftOnSecurity configuration
- **Windows Event Log Collection** - Security, System, Application logs
- **Automatic Forwarding** - Configured to send logs to siem.frostylabs.local:9997

## Target Servers

- **win-dc01** (192.168.139.10) - Domain Controller
- **win-srv01** (192.168.139.11) - Member Server
- Easily extendable to additional Windows servers

## Prerequisites

### 1. On Windows Servers

Each Windows server must have WinRM configured for Ansible. Run this PowerShell script as Administrator:

```powershell
# Already done if you ran scripts/configure-winrm.ps1
Set-ExecutionPolicy Bypass -Scope Process -Force
.\scripts\configure-winrm.ps1
```

This configures:
- WinRM HTTPS listener on port 5986
- Basic authentication
- Firewall rules

### 2. On Splunk Server (192.168.139.20)

**Note:** If you installed Splunk using the `playbooks/splunk-server.yml` playbook, receiving port 9997 and the windows index are already configured automatically. You can skip this step.

If you need to configure manually:

```bash
# SSH to Splunk server
ssh vagrant@192.168.139.20

# Enable receiving on port 9997
sudo -u splunk /opt/splunk/bin/splunk enable listen 9997 -auth admin:Admin123!

# Create Windows index
sudo -u splunk /opt/splunk/bin/splunk add index windows -auth admin:Admin123!
```

### 3. On Ansible Control Machine

Set up Python virtual environment with required libraries:

```bash
# Run the setup script (one-time setup)
./setup-venv.sh

# Activate the virtual environment
source venv/bin/activate
```

**Note:** You need to activate the venv every time you want to run Ansible:
```bash
source venv/bin/activate
```

To deactivate when done:
```bash
deactivate
```

### 4. DNS Configuration

Add DNS record for Splunk server:
- **Hostname:** siem.frostylabs.local
- **IP:** 192.168.139.20

On your DC, run:
```powershell
Add-DnsServerResourceRecordA -Name "siem" -ZoneName "frostylabs.local" -IPv4Address "192.168.139.20"
```

### 5. Update Credentials

Edit `inventory.yml` and set your Domain Administrator password:

```yaml
ansible_user: "FROSTYLABS\\Administrator"
ansible_password: "YOUR_ACTUAL_PASSWORD"  # CHANGE THIS!
```

## File Structure

```
siem-lab/
├── ansible.cfg                      # Ansible configuration
├── inventory.yml                    # Inventory with Windows and Linux hosts
├── playbooks/
│   ├── splunk-server.yml            # Splunk server installation playbook
│   ├── forwarder-windows.yml        # Windows forwarder playbook
│   └── forwarder-linux.yml          # Linux forwarder playbook
├── scripts/
│   ├── configure-winrm.ps1          # WinRM setup script
│   └── verify-forwarders.sh         # Forwarder verification script
├── docs/
│   ├── windows-forwarder.md         # This file
│   └── linux-forwarder.md           # Linux forwarder documentation
├── requirements.txt                 # Python dependencies
├── setup-venv.sh                    # Virtual environment setup script
└── README.md                        # Main project documentation
```

## Quick Start

1. **Set up Python environment** (one-time):
   ```bash
   ./setup-venv.sh
   source venv/bin/activate
   ```

2. **Test connectivity** to Windows servers:
   ```bash
   ansible windows_hosts -m win_ping
   ```

2. **Run the playbook**:
   ```bash
   ansible-playbook playbooks/forwarder-windows.yml
   ```

3. **Verify deployment**:
   ```bash
   # Check Splunk Forwarder status
   ansible windows_hosts -m win_shell -a "Get-Service SplunkForwarder | Format-List"

   # Check Sysmon status
   ansible windows_hosts -m win_shell -a "Get-Service Sysmon64 | Format-List"
   ```

## What Gets Installed

### Splunk Universal Forwarder
- **Version:** 9.3.0
- **Install Path:** C:\Program Files\SplunkUniversalForwarder
- **Service:** SplunkForwarder (Automatic startup)
- **Configuration:**
  - Forwards to: siem.frostylabs.local:9997
  - Collects: Windows Event Logs + Sysmon

### Sysmon
- **Version:** Latest from Microsoft Sysinternals
- **Configuration:** SwiftOnSecurity config (industry best practice)
- **Service:** Sysmon64 (Automatic startup)
- **Logs to:** Microsoft-Windows-Sysmon/Operational event channel

### Log Sources Forwarded

| Log Source | Index | Sourcetype |
|------------|-------|------------|
| Windows Security | windows | WinEventLog:Security |
| Windows System | windows | WinEventLog:System |
| Windows Application | windows | WinEventLog:Application |
| Sysmon | windows | WinEventLog:Sysmon |

## Extending to Additional Servers

To add more Windows servers (e.g., win-srv02):

1. **Run scripts/configure-winrm.ps1** on the new server

2. **Add to inventory.yml** under `windows_hosts.hosts`:
   ```yaml
   win-srv02:
     ansible_host: 192.168.139.12
   ```

3. **Run the playbook** - it will only configure the new server:
   ```bash
   ansible-playbook playbooks/forwarder-windows.yml --limit win-srv02
   ```

No playbook modifications needed!

## Verification in Splunk

After deployment, verify logs are being received:

1. **Login to Splunk Web:**
   - URL: http://192.168.139.20:8000
   - Username: admin
   - Password: Admin123!

2. **Search for Windows logs:**
   ```spl
   index=windows
   ```

3. **Check each host:**
   ```spl
   index=windows host=win-dc01
   index=windows host=win-srv01
   ```

4. **Verify Sysmon logs:**
   ```spl
   index=windows sourcetype=WinEventLog:Sysmon
   ```

5. **Check log volume by sourcetype:**
   ```spl
   index=windows | stats count by sourcetype
   ```

## Troubleshooting

### WinRM Connection Issues

Test WinRM connectivity:
```bash
ansible windows_hosts -m win_ping
```

If it fails:
- Verify WinRM is configured: Run scripts/configure-winrm.ps1 on Windows server
- Check firewall: Port 5986 must be open
- Verify credentials: Check ansible_user and ansible_password in inventory.yml
- Test manually:
  ```bash
  winrs -r:https://192.168.139.10:5986 -u:FROSTYLABS\Administrator -p:Password123 "ipconfig"
  ```

### Splunk Forwarder Not Sending Data

Check forwarder connectivity:
```bash
# On Windows server
"C:\Program Files\SplunkUniversalForwarder\bin\splunk.exe" list forward-server
```

Check connection status:
```bash
# On Windows server (PowerShell)
Get-Content "C:\Program Files\SplunkUniversalForwarder\var\log\splunk\splunkd.log" | Select-String -Pattern "connected"
```

Verify outputs.conf:
```bash
ansible windows_hosts -m win_shell -a "Get-Content 'C:\Program Files\SplunkUniversalForwarder\etc\system\local\outputs.conf'"
```

### Sysmon Not Logging

Check Sysmon service:
```powershell
Get-Service Sysmon64
Get-EventLog -LogName "Microsoft-Windows-Sysmon/Operational" -Newest 10
```

Verify configuration:
```powershell
sysmon64.exe -c
```

### Re-running the Playbook

The playbook is idempotent - safe to run multiple times:
```bash
ansible-playbook install-splunk-forwarder.yml
```

It will:
- Skip installation if already installed
- Update configurations if changed
- Restart services only when needed

## Customization

### Change Sysmon Configuration

Edit playbook variable `sysmon_config_url` to use a custom config:
```yaml
sysmon_config_url: "https://your-url/custom-sysmon-config.xml"
```

### Change Splunk Version

Edit playbook variables:
```yaml
splunk_uf_version: "9.3.0"
splunk_uf_build: "51ccf43db5bd"
```

### Add Custom Log Sources

Edit the inputs.conf section in the playbook to add more sources:
```yaml
[WinEventLog://Microsoft-Windows-PowerShell/Operational]
disabled = 0
index = windows
sourcetype = WinEventLog:PowerShell
```

### Change Forwarding Destination

Edit inventory.yml:
```yaml
splunk_indexer: "different-indexer.example.com"
splunk_indexer_port: 9997
```

## Security Considerations

1. **Credentials in Plain Text:**
   - Current setup stores password in inventory.yml (acceptable for lab)
   - For production, use ansible-vault:
     ```bash
     ansible-vault encrypt_string 'YourPassword' --name 'ansible_password'
     ```

2. **WinRM HTTPS:**
   - Currently using self-signed certificates
   - For production, use CA-signed certificates

3. **Least Privilege:**
   - Consider creating a dedicated service account instead of using Domain Admin
   - Grant only necessary permissions

## Uninstallation

To remove Splunk Universal Forwarder and Sysmon:

```bash
# Uninstall via Ansible
ansible windows_hosts -m win_package -a "product_id='{B1622BB3-41A8-4C61-B97A-FE59CB0FDF46}' state=absent"

# Uninstall Sysmon
ansible windows_hosts -m win_command -a "sysmon64.exe -u"
```

Or manually on Windows:
```powershell
# Uninstall Splunk UF
msiexec /x {B1622BB3-41A8-4C61-B97A-FE59CB0FDF46} /qn

# Uninstall Sysmon
C:\Windows\Temp\Sysmon\Sysmon64.exe -u
```

## Additional Resources

- [Splunk Universal Forwarder Documentation](https://docs.splunk.com/Documentation/Forwarder)
- [Sysmon Documentation](https://docs.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [SwiftOnSecurity Sysmon Config](https://github.com/SwiftOnSecurity/sysmon-config)
- [Ansible Windows Modules](https://docs.ansible.com/ansible/latest/collections/ansible/windows/)

## Support

For issues or questions:
1. Check the Troubleshooting section above
2. Review Splunk forwarder logs: `C:\Program Files\SplunkUniversalForwarder\var\log\splunk\splunkd.log`
3. Review Sysmon event log: Event Viewer > Applications and Services Logs > Microsoft > Windows > Sysmon
