#!/bin/bash
# Comprehensive verification script for all Splunk forwarders

echo "=============================================="
echo "Splunk Log Forwarding Verification"
echo "=============================================="
echo ""

# Check if venv is activated
if [ -z "$VIRTUAL_ENV" ]; then
    echo "Activating virtual environment..."
    source venv/bin/activate 2>/dev/null || true
fi

echo "1. Checking SPLUNK SERVER - Receiving Status"
echo "----------------------------------------------"
ssh vagrant@192.168.139.20 "sudo netstat -tlnp | grep 9997" || echo "Port 9997 not listening!"

echo ""
echo "2. Checking WINDOWS FORWARDERS"
echo "----------------------------------------------"
echo "Win-DC01 and Win-Srv01 Service Status:"
ansible windows_hosts -m win_shell -a "Get-Service SplunkForwarder,Sysmon64 | Format-Table Name,Status -AutoSize" 2>/dev/null || echo "Windows hosts unreachable"

echo ""
echo "3. Checking LINUX FORWARDER"
echo "----------------------------------------------"
echo "Linux-Srv01 Service Status:"
ansible linux_hosts -m shell -a "systemctl is-active SplunkForwarder auditd || /opt/splunkforwarder/bin/splunk status" 2>/dev/null || echo "Linux host unreachable"

echo ""
echo "4. Checking FORWARDER CONNECTIONS"
echo "----------------------------------------------"

echo "Windows Forwarders:"
ansible windows_hosts -m win_shell -a "'C:\Program Files\SplunkUniversalForwarder\bin\splunk.exe' list forward-server" 2>/dev/null | grep -A2 "siem.frostylabs.local" || echo "Windows forward servers not configured"

echo ""
echo "Linux Forwarder:"
ansible linux_hosts -m shell -a "/opt/splunkforwarder/bin/splunk list forward-server -auth admin:ChangeMeForwarder123!" 2>/dev/null | grep -A2 "siem.frostylabs.local" || echo "Linux forward server not configured"

echo ""
echo "5. Quick Event Count Check on SPLUNK"
echo "----------------------------------------------"
ssh vagrant@192.168.139.20 "sudo -u splunk /opt/splunk/bin/splunk search 'index=* | stats count by host index' -auth admin:Admin123! -maxout 0" 2>/dev/null || echo "Unable to run search on Splunk"

echo ""
echo "=============================================="
echo "Verification Complete!"
echo ""
echo "To see detailed logs in Splunk Web:"
echo "  URL: http://192.168.139.20:8000"
echo "  Username: admin"
echo "  Password: Admin123!"
echo ""
echo "Recommended searches:"
echo "  index=* | stats count by host"
echo "  index=windows"
echo "  index=linux"
echo "=============================================="
