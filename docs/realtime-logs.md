# 📊 Real-Time Log Collection Guide

Four methods to collect Active Directory logs in real-time from the lab VMs.

---

## Method 1: WinRM Pull (Simplest)

Poll events periodically via PowerShell remoting. No additional software needed.

```powershell
$cred = Get-Credential  # CORP\vagrant / vagrant

# One-shot: last 50 security events
Invoke-Command -ComputerName DC01 -Credential $cred -ScriptBlock {
    Get-WinEvent -LogName Security -MaxEvents 50 |
        Select-Object TimeCreated, Id, Message |
        Format-Table -AutoSize
}

# Continuous monitoring loop
$lastTime = (Get-Date).AddMinutes(-5)
while ($true) {
    $events = Invoke-Command -ComputerName DC01 -Credential $cred -ScriptBlock {
        param($since)
        Get-WinEvent -FilterHashtable @{
            LogName = 'Security'
            StartTime = $since
        } -ErrorAction SilentlyContinue |
            Select-Object TimeCreated, Id, 
                @{N='Short';E={$_.Message.Split("`n")[0]}}
    } -ArgumentList $lastTime

    if ($events) {
        $events | Format-Table -AutoSize
        $lastTime = ($events | Sort-Object TimeCreated | Select-Object -Last 1).TimeCreated
    }
    Start-Sleep 10
}
```

### Targeted Queries

```powershell
# Failed logons (4625)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4625} -MaxEvents 20

# Kerberos TGS requests (4769) — Kerberoasting detection
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4769} -MaxEvents 20

# Group changes (4728, 4732, 4756)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4728,4732,4756} -MaxEvents 20

# PowerShell script blocks (4104)
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-PowerShell/Operational';Id=4104} -MaxEvents 10
```

---

## Method 2: NXLog → Syslog (Recommended for Production)

NXLog CE is automatically installed on DC01 by `install-nxlog.ps1`. It forwards events as JSON via TCP/1514.

### Receive on Linux/macOS

```bash
# Quick test — raw output
nc -l -p 1514

# With socat (persistent)
socat TCP-LISTEN:1514,fork,reuseaddr STDOUT

# Parse JSON with jq
socat TCP-LISTEN:1514,fork STDOUT | jq -r '.EventID + " " + .Message'

# Save to file
socat TCP-LISTEN:1514,fork OPEN:/var/log/ad-lab.json,creat,append
```

### Receive on Windows

```powershell
# Simple TCP listener
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, 1514)
$listener.Start()
Write-Host "Listening on port 1514..."
while ($true) {
    $client = $listener.AcceptTcpClient()
    $stream = $client.GetStream()
    $reader = [System.IO.StreamReader]::new($stream)
    while ($line = $reader.ReadLine()) {
        $event = $line | ConvertFrom-Json
        Write-Host "[$($event.EventTime)] Event $($event.EventID): $($event.Message)" -ForegroundColor Cyan
    }
    $client.Close()
}
```

### Change NXLog Destination

Edit `C:\Program Files\nxlog\conf\nxlog.conf` on DC01:
```
<Output syslog_out>
    Module  om_tcp
    Host    YOUR_IP_HERE
    Port    1514
</Output>
```
Then restart: `Restart-Service nxlog`

---

## Method 3: Windows Event Forwarding (WEF)

Enterprise-grade, built into Windows. Best for multi-DC environments.

### On the Collector (Hyper-V Host)

```powershell
# Enable Windows Event Collector service
wecutil qc /q

# Create subscription
wecutil cs C:\ad-lab-subscription.xml
```

Example subscription XML (`ad-lab-subscription.xml`):
```xml
<Subscription xmlns="http://schemas.microsoft.com/2006/03/windows/events/subscription">
    <SubscriptionId>ADSecurityLab</SubscriptionId>
    <SubscriptionType>CollectorInitiated</SubscriptionType>
    <Description>AD Security Lab events</Description>
    <Enabled>true</Enabled>
    <Uri>http://schemas.microsoft.com/wbem/wsman/1/windows/EventLog</Uri>
    <ConfigurationMode>Normal</ConfigurationMode>
    <Query>
        <![CDATA[
        <QueryList>
            <Query Id="0" Path="Security">
                <Select Path="Security">*[System[(EventID=4624 or EventID=4625 or EventID=4648 or EventID=4672 or EventID=4720 or EventID=4726 or EventID=4728 or EventID=4732 or EventID=4740 or EventID=4768 or EventID=4769 or EventID=5136)]]</Select>
            </Query>
            <Query Id="1" Path="Microsoft-Windows-PowerShell/Operational">
                <Select Path="Microsoft-Windows-PowerShell/Operational">*[System[(EventID=4104)]]</Select>
            </Query>
        </QueryList>
        ]]>
    </Query>
    <ReadExistingEvents>false</ReadExistingEvents>
    <TransportName>HTTP</TransportName>
    <EventSources>
        <EventSource Enabled="true">
            <Address>DC01.corp.lab</Address>
        </EventSource>
    </EventSources>
</Subscription>
```

### View Forwarded Events

```powershell
Get-WinEvent -LogName "ForwardedEvents" -MaxEvents 50
```

---

## Method 4: ETW Real-Time Tracing

Direct kernel-level event tracing. Lowest latency, most detailed.

```powershell
# Start a real-time trace session
logman start ADLabTrace -p "Microsoft-Windows-Security-Auditing" `
    -o C:\ADLabTrace.etl -ets

# Also trace NTLM
logman update ADLabTrace -p "Microsoft-Windows-NTLM" -ets

# Also trace Kerberos  
logman update ADLabTrace -p "Microsoft-Windows-Security-Kerberos" -ets

# Stop and analyze
logman stop ADLabTrace -ets

# Convert to XML for analysis
tracerpt C:\ADLabTrace.etl -o C:\ADLabTrace.xml -of XML
```

### Real-Time Console Output

```powershell
# Requires Windows Performance Toolkit
xperf -start ADLab -on Microsoft-Windows-Security-Auditing -f C:\adlab.etl
# ... run your tests ...
xperf -stop ADLab
xperf -i C:\adlab.etl -o C:\adlab.txt -a dumper
```

---

## Comparison

| Method | Latency | Setup | Reliability | Best For |
|--------|---------|-------|-------------|----------|
| WinRM Pull | ~10s | None | ⭐⭐⭐ | Quick testing |
| NXLog/Syslog | ~1s | Low | ⭐⭐⭐⭐ | Continuous monitoring |
| WEF | ~5s | Medium | ⭐⭐⭐⭐⭐ | Enterprise/multi-DC |
| ETW | <100ms | High | ⭐⭐⭐⭐⭐ | Deep analysis |
