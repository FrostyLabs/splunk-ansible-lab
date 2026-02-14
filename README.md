# SIEM Lab - Automated Splunk Deployment

Automated deployment of a complete Splunk SIEM environment using Ansible. This project includes playbooks for installing Splunk Enterprise server and deploying Universal Forwarders to both Windows and Linux hosts.

## Overview

This project provides:
- **Splunk Enterprise Server** (9.3.0) - Central SIEM platform on Ubuntu
- **Windows Forwarders** - Universal Forwarder + Sysmon on Windows servers
- **Linux Forwarders** - Universal Forwarder + Auditd on Linux servers
- **Automated Configuration** - Receiving ports, indexes, and log sources pre-configured

> **Warning — Default Credentials**
> This project ships with default lab passwords in `inventory.yml`, playbooks, and scripts (e.g. `Admin123!`, `StrongPass123!`, `ChangeMeForwarder123!`). These are intended **only for isolated lab/test environments**. If you deploy this in any network accessible to others, **change all passwords immediately** and consider using [Ansible Vault](https://docs.ansible.com/ansible/latest/vault_guide/index.html) to encrypt sensitive variables.

## Lab Architecture

```
┌──────────────────────────────────────────────────────────┐
│                    Ansible Control Node                  │
│               (runs playbooks from here)                 │
└──────────┬───────────────┬───────────────┬───────────────┘
           │ SSH           │ SSH           │ WinRM (HTTPS)
           ▼               ▼               ▼
┌──────────────────┐ ┌─────────────┐ ┌─────────────────────┐
│  Splunk Server   │ │ Linux Host  │ │   Windows Hosts     │
│  192.168.139.20  │ │ .139.14     │ │ DC01: .139.10       │
│                  │ │             │ │ SRV01: .139.11      │
│  - Splunk 9.3.0  │ │ - Splunk UF │ │ - Splunk UF         │
│  - Web UI :8000  │ │ - Auditd    │ │ - Sysmon            │
│  - Recv :9997    │ │             │ │                     │
└──────────────────┘ └─────────────┘ └─────────────────────┘
```

## Quick Start

### 1. Set Up Python Environment

```bash
# Create virtual environment and install dependencies (one-time)
./setup-venv.sh

# Activate the virtual environment
source venv/bin/activate
```

You need to run `source venv/bin/activate` every time you open a new terminal before running Ansible commands.

### 2. Configure Credentials

Edit `inventory.yml` and update passwords for your environment:

```yaml
# Splunk admin password
splunk_admin_password: "YourSplunkPassword"

# Windows domain admin credentials
ansible_user: "YOURDOMAIN\\Administrator"
ansible_password: "YourWindowsPassword"
```

### 3. Deploy

**Option A: Deploy everything at once** (recommended for initial setup)

```bash
ansible-playbook site.yml
```

This deploys in order: Splunk Server, Windows Forwarders, Linux Forwarders.

**Option B: Deploy components individually**

```bash
# Test connectivity first
ansible splunk_servers -m ping
ansible windows_hosts -m win_ping
ansible linux_hosts -m ping

# Deploy individually
ansible-playbook playbooks/splunk-server.yml
ansible-playbook playbooks/forwarder-windows.yml
ansible-playbook playbooks/forwarder-linux.yml
```

### 4. Verify Deployment

```bash
./scripts/verify-forwarders.sh
```

Or search in Splunk Web at `http://<splunk-server>:8000`:
```spl
index=* | stats count by host index
```

## Project Structure

```
siem-lab/
├── ansible.cfg                      # Ansible configuration
├── inventory.yml                    # Host inventory and variables
├── site.yml                         # Master playbook (deploys everything)
├── requirements.txt                 # Python dependencies
├── setup-venv.sh                    # Virtual environment setup script
├── README.md
├── playbooks/
│   ├── splunk-server.yml            # Splunk Enterprise deployment
│   ├── forwarder-windows.yml        # Windows UF + Sysmon deployment
│   └── forwarder-linux.yml          # Linux UF + Auditd deployment
├── scripts/
│   ├── configure-winrm.ps1          # WinRM setup for Windows hosts
│   └── verify-forwarders.sh         # Verify all forwarders are working
└── docs/
    ├── windows-forwarder.md         # Windows forwarder documentation
    └── linux-forwarder.md           # Linux forwarder documentation
```

## Documentation

- **[Windows Forwarder Guide](docs/windows-forwarder.md)** - Deploy Splunk UF + Sysmon to Windows servers
- **[Linux Forwarder Guide](docs/linux-forwarder.md)** - Deploy Splunk UF + Auditd to Linux servers

## What Gets Deployed

### Splunk Server (`playbooks/splunk-server.yml`)
- Installs Splunk Enterprise 9.3.0
- Enables receiving port 9997
- Creates `windows` and `linux` indexes
- Configures email alert security settings

### Windows Forwarders (`playbooks/forwarder-windows.yml`)
- Installs Splunk Universal Forwarder 9.3.0
- Installs Sysmon with [SwiftOnSecurity](https://github.com/SwiftOnSecurity/sysmon-config) config
- Collects Windows Security, System, Application, and Sysmon event logs
- Forwards to Splunk server on port 9997

### Linux Forwarders (`playbooks/forwarder-linux.yml`)
- Installs Splunk Universal Forwarder 9.3.0
- Installs and configures Auditd with security rules
- Monitors syslog, auth.log, kern.log, and audit logs
- Auto-detects and monitors Nginx/Apache if present
- Forwards to Splunk server on port 9997

## Prerequisites

### Control Machine
- Python 3.8+
- Ansible 2.15+
- SSH access to Linux hosts
- WinRM access to Windows hosts (port 5986/HTTPS)

### Target Hosts
- **Splunk Server:** Ubuntu 22.04/24.04, 4GB+ RAM, 20GB+ disk
- **Windows Hosts:** Windows Server 2019/2022 with WinRM configured (`scripts/configure-winrm.ps1`)
- **Linux Hosts:** Ubuntu 22.04/24.04 with SSH access

## Common Tasks

### Add a New Forwarder
```bash
# 1. Add host to inventory.yml under windows_hosts or linux_hosts
# 2. Run the appropriate playbook with --limit
ansible-playbook playbooks/forwarder-windows.yml --limit new-host
ansible-playbook playbooks/forwarder-linux.yml --limit new-host
```

### Re-run Playbooks
All playbooks are idempotent and safe to re-run:
```bash
ansible-playbook site.yml
```

### Verify Logs in Splunk
```spl
index=*                              # All logs
index=windows                        # Windows logs
index=linux                          # Linux logs
index=* host=win-dc01                # By host
index=* | stats count by host index  # Event count summary
```

## Troubleshooting

### Windows Connection Issues
```bash
ansible windows_hosts -m win_ping

# If fails, run on the Windows host:
.\scripts\configure-winrm.ps1
```

### Linux Connection Issues
```bash
ansible linux_hosts -m ping
```

### No Logs in Splunk
```bash
# Check forwarder status
ansible windows_hosts -m win_shell -a "Get-Service SplunkForwarder"
ansible linux_hosts -m shell -a "systemctl status SplunkForwarder" -b

# Verify receiving port on Splunk server
ssh vagrant@<splunk-ip> "sudo netstat -tlnp | grep 9997"

# Run full verification
./scripts/verify-forwarders.sh
```

## Security Notes

1. **Change all default passwords** before deploying outside an isolated lab
2. **Use Ansible Vault** to encrypt sensitive variables for anything beyond local testing
3. **Configure firewall rules** on all hosts
4. **Enable SSL/TLS** for production Splunk deployments
5. **WinRM** uses self-signed certificates — use CA-signed certs in production
6. **Review audit rules** in the Linux forwarder playbook for your environment

## License

This project is for educational and lab purposes. Splunk Free Edition is free to use with limitations.

## Additional Resources

- [Splunk Documentation](https://docs.splunk.com/)
- [Sysmon Documentation](https://docs.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [SwiftOnSecurity Sysmon Config](https://github.com/SwiftOnSecurity/sysmon-config)
- [Linux Auditd Best Practices](https://github.com/Neo23x0/auditd)
- [Ansible Windows Modules](https://docs.ansible.com/ansible/latest/collections/ansible/windows/)
- [Ansible Vault Guide](https://docs.ansible.com/ansible/latest/vault_guide/index.html)
