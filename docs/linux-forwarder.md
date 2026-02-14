# Splunk Universal Forwarder - Linux Deployment

Automated deployment of Splunk Universal Forwarder and Auditd to Linux servers using Ansible.

## Overview

This playbook installs and configures:
- **Splunk Universal Forwarder 9.3.0** - Forwards logs to Splunk SIEM
- **Auditd** - Linux audit daemon for security monitoring (similar to Sysmon for Windows)
- **Comprehensive Log Collection** - System, security, and application logs
- **Automatic Forwarding** - Configured to send logs to siem.frostylabs.local:9997

## Target Servers

- **linux-srv01** (192.168.139.14) - Domain-joined Linux server
- Easily extendable to additional Linux servers

## Logs Forwarded

| Log Source | Path | Sourcetype | Description |
|------------|------|------------|-------------|
| **System Logs** | /var/log/syslog | syslog | General system messages |
| **Auth Logs** | /var/log/auth.log | linux_secure | Authentication events |
| **Kernel Logs** | /var/log/kern.log | linux_messages | Kernel messages |
| **Auditd Logs** | /var/log/audit/audit.log | linux_audit | Security audit trail |
| **Nginx** (if present) | /var/log/nginx/*.log | nginx:access, nginx:error | Web server logs |
| **Apache** (if present) | /var/log/apache2/*.log | apache:access, apache:error | Web server logs |

All logs are forwarded to `index=linux` on the Splunk server.

## Prerequisites

### 1. On Splunk Server (192.168.139.20)

The linux index is automatically created when you run the updated `playbooks/splunk-server.yml` playbook.

To create manually if needed:
```bash
ssh vagrant@192.168.139.20
sudo -u splunk /opt/splunk/bin/splunk add index linux -auth admin:Admin123!
```

### 2. On Linux Target (linux-srv01)

- Ubuntu 22.04/24.04
- SSH access via vagrant user
- sudo privileges
- Network connectivity to Splunk server

### 3. DNS Configuration

Ensure DNS record exists:
```bash
# Test DNS resolution
dig siem.frostylabs.local

# Should resolve to 192.168.139.20
```

## Quick Start

1. **Test connectivity** to Linux host:
   ```bash
   ansible linux_hosts -m ping
   ```

2. **Run the playbook**:
   ```bash
   ansible-playbook playbooks/forwarder-linux.yml
   ```

3. **Verify deployment**:
   ```bash
   # Check Splunk UF status
   ansible linux_hosts -m shell -a "systemctl status SplunkForwarder"

   # Check auditd status
   ansible linux_hosts -m shell -a "systemctl status auditd"
   ```

## What Gets Installed

### Splunk Universal Forwarder
- **Version:** 9.3.0 (matches Splunk server)
- **Install Path:** /opt/splunkforwarder
- **Service:** SplunkForwarder (systemd)
- **User:** splunk
- **Auto-start:** Enabled

### Auditd (Linux Audit Daemon)
- **Purpose:** Security event monitoring (like Sysmon for Windows)
- **Install Path:** System package
- **Service:** auditd (systemd)
- **Log Path:** /var/log/audit/audit.log

### Audit Rules Configured

The playbook configures comprehensive audit rules for:

**File System Monitoring:**
- /etc/passwd, /etc/group, /etc/shadow (identity files)
- /etc/sudoers (privilege configuration)
- /etc/ssh/sshd_config (SSH configuration)
- /etc/hosts, /etc/network (network configuration)

**Process Monitoring:**
- All process executions (execve syscall)

**Network Monitoring:**
- Socket connections
- Network connections

**Login/Logout Monitoring:**
- /var/log/lastlog
- /var/run/faillock
- /var/log/wtmp, /var/log/btmp

**Privilege Escalation:**
- setuid, setgid operations

**File Operations:**
- File deletions and renames

## File Structure

```
siem-lab/
├── ansible.cfg                          # Ansible configuration
├── inventory.yml                        # Updated with linux_hosts group
├── playbooks/
│   ├── splunk-server.yml                # Updated to create linux index
│   └── forwarder-linux.yml              # This playbook
├── docs/
│   └── linux-forwarder.md               # This file
└── ... (other files)
```

## Extending to Additional Servers

To add more Linux servers:

1. **Add to inventory.yml** under `linux_hosts.hosts`:
   ```yaml
   linux-srv02:
     ansible_host: 192.168.139.15
   ```

2. **Run playbook**:
   ```bash
   ansible-playbook playbooks/forwarder-linux.yml --limit linux-srv02
   ```

No playbook changes needed!

## Verification in Splunk

After deployment, verify logs are being received:

1. **Login to Splunk Web:**
   ```
   URL: http://192.168.139.20:8000
   Username: admin
   Password: Admin123!
   ```

2. **Search for Linux logs:**
   ```spl
   index=linux
   ```

3. **Check by host:**
   ```spl
   index=linux host=linux-srv01
   ```

4. **Check by sourcetype:**
   ```spl
   # System logs
   index=linux sourcetype=syslog

   # Authentication logs
   index=linux sourcetype=linux_secure

   # Audit logs (security events)
   index=linux sourcetype=linux_audit

   # Kernel logs
   index=linux sourcetype=linux_messages
   ```

5. **Count events by sourcetype:**
   ```spl
   index=linux | stats count by sourcetype
   ```

6. **View recent auditd security events:**
   ```spl
   index=linux sourcetype=linux_audit
   | head 100
   ```

## Sample Auditd Events

**File modification:**
```spl
index=linux sourcetype=linux_audit key=identity
| search /etc/passwd OR /etc/shadow
```

**Process execution:**
```spl
index=linux sourcetype=linux_audit key=exec
| table _time comm exe
```

**Login attempts:**
```spl
index=linux sourcetype=linux_audit key=logins
```

**Privilege escalation:**
```spl
index=linux sourcetype=linux_audit key=privilege_escalation
```

## Troubleshooting

### Forwarder Not Sending Data

**Check forwarder service:**
```bash
ansible linux_hosts -m shell -a "systemctl status SplunkForwarder"
```

**Check forwarding configuration:**
```bash
ansible linux_hosts -m shell -a "/opt/splunkforwarder/bin/splunk list forward-server"
```

**Check forwarder logs:**
```bash
ansible linux_hosts -m shell -a "tail -50 /opt/splunkforwarder/var/log/splunk/splunkd.log"
```

**Test connectivity to Splunk:**
```bash
ansible linux_hosts -m shell -a "nc -zv siem.frostylabs.local 9997"
```

### Auditd Not Logging

**Check auditd status:**
```bash
ansible linux_hosts -m shell -a "systemctl status auditd"
```

**Check audit rules:**
```bash
ansible linux_hosts -m shell -a "auditctl -l"
```

**Generate test audit event:**
```bash
# Trigger file modification audit
ansible linux_hosts -m shell -a "touch /etc/test-audit-file && rm /etc/test-audit-file"

# Search in Splunk
index=linux sourcetype=linux_audit test-audit-file
```

### No Logs in Splunk

**Verify index exists:**
```bash
ssh vagrant@192.168.139.20
sudo -u splunk /opt/splunk/bin/splunk list index linux
```

**Verify receiving port:**
```bash
ssh vagrant@192.168.139.20
sudo netstat -tlnp | grep 9997
```

**Check inputs are configured:**
```bash
ansible linux_hosts -m shell -a "cat /opt/splunkforwarder/etc/system/local/inputs.conf"
```

## Re-running the Playbook

The playbook is idempotent - safe to run multiple times:
```bash
ansible-playbook playbooks/forwarder-linux.yml
```

It will:
- Skip installation if already installed
- Update configurations if changed
- Restart services only when needed

## Customization

### Add Custom Log Sources

Edit the playbook's inputs.conf section to add more log files:

```yaml
[monitor:///var/log/myapp/app.log]
disabled = false
index = linux
sourcetype = myapp
```

### Change Auditd Rules

Edit the playbook's auditd rules section to add custom monitoring:

```yaml
# Monitor specific application directory
-w /opt/myapp/ -p wa -k myapp_changes
```

### Change Forwarding Destination

Edit `inventory.yml`:
```yaml
splunk_indexer: "different-siem.example.com"
splunk_indexer_port: 9997
```

## Comparison: Linux vs Windows Forwarding

| Feature | Linux (Auditd) | Windows (Sysmon) |
|---------|----------------|------------------|
| **Process Monitoring** | execve syscall | Process Creation (Event ID 1) |
| **File Monitoring** | inotify watches | File Creation (Event ID 11) |
| **Network Monitoring** | socket/connect syscalls | Network Connection (Event ID 3) |
| **Configuration** | /etc/audit/rules.d/ | sysmonconfig.xml |
| **Log Location** | /var/log/audit/audit.log | Windows Event Log |
| **Index** | linux | windows |

Both provide comprehensive security monitoring for their respective platforms.

## Security Considerations

1. **Audit Log Size:**
   - Auditd logs can grow large with aggressive rules
   - Default rotation is configured
   - Monitor disk space

2. **Performance Impact:**
   - Extensive audit rules may impact performance
   - Test in development first
   - Adjust rules based on needs

3. **Sensitive Data:**
   - Audit logs may contain sensitive information
   - Secure Splunk index with appropriate access controls
   - Consider data retention policies

## Additional Resources

- [Splunk Universal Forwarder Documentation](https://docs.splunk.com/Documentation/Forwarder)
- [Linux Auditd Documentation](https://linux.die.net/man/8/auditd)
- [Auditd Best Practices](https://github.com/Neo23x0/auditd)
- [Ansible Linux Modules](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/)

## Uninstallation

To remove Splunk UF and Auditd:

```bash
# Stop services
ansible linux_hosts -m systemd -a "name=SplunkForwarder state=stopped enabled=no" -b
ansible linux_hosts -m systemd -a "name=auditd state=stopped enabled=no" -b

# Remove packages
ansible linux_hosts -m apt -a "name=splunkforwarder state=absent purge=yes" -b
ansible linux_hosts -m apt -a "name=auditd state=absent purge=yes" -b

# Remove directories
ansible linux_hosts -m file -a "path=/opt/splunkforwarder state=absent" -b
```

## Support

For issues or questions about Linux log forwarding, check:
1. Splunk forwarder logs: `/opt/splunkforwarder/var/log/splunk/splunkd.log`
2. Auditd logs: `/var/log/audit/audit.log`
3. System logs: `/var/log/syslog`
