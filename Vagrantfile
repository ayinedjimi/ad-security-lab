# -*- mode: ruby -*-
# StarParrot AD Test Lab — Hyper-V
# Crée un domaine Active Directory complet avec logs temps réel
#
# Prérequis : Windows Server avec Hyper-V + Vagrant
#   choco install vagrant -y
#
# Usage (PowerShell admin) :
#   vagrant up --provider=hyperv        # Démarrer tout le lab
#   vagrant up dc01 --provider=hyperv   # Démarrer seulement le DC
#   vagrant provision dc01              # Re-provisionner le DC
#   vagrant destroy -f                  # Tout supprimer

ENV['VAGRANT_DEFAULT_PROVIDER'] = 'hyperv'

Vagrant.configure("2") do |config|

  # ════════════════════════════════════════════════════════════
  # Variables globales
  # ════════════════════════════════════════════════════════════
  DOMAIN        = "corp.lab"
  NETBIOS       = "CORP"
  DC_IP         = "192.168.56.10"
  WS_IP         = "192.168.56.20"
  SAFE_PASSWORD = "P@ssw0rd!Lab2024"
  SVC_PASSWORD  = "St@rP@rr0t!2024"
  HYPERV_SWITCH = "StarParrot-Lab"  # Switch virtuel Hyper-V

  # Disable default synced folder for all VMs
  config.vm.synced_folder ".", "/vagrant", disabled: true

  # ════════════════════════════════════════════════════════════
  # DC01 — Domain Controller (Windows Server 2022)
  # ════════════════════════════════════════════════════════════
  config.vm.define "dc01", primary: true do |dc|
    dc.vm.synced_folder ".", "/vagrant", type: "smb",
      smb_username: ENV['VAGRANT_SMB_USERNAME'],
      smb_password: ENV['VAGRANT_SMB_PASSWORD']
    dc.vm.box = "gusztavvargadr/windows-server-2022-standard"
    dc.vm.hostname = "DC01"

    dc.vm.communicator = "winrm"
    dc.winrm.username = "vagrant"
    dc.winrm.password = "vagrant"
    dc.winrm.transport = :plaintext
    dc.winrm.basic_auth_only = true
    dc.winrm.timeout = 1800  # 30 min pour la promo DC

    dc.vm.provider "hyperv" do |hv|
      hv.vmname = "StarParrot-DC01"
      hv.memory = 4096
      hv.maxmemory = 4096
      hv.cpus = 2
      hv.enable_virtualization_extensions = true
      hv.linked_clone = true
      hv.vm_integration_services = {
        guest_service_interface: true,
        heartbeat: true,
        key_value_pair_exchange: true,
        shutdown: true,
        time_synchronization: true
      }
    end

    dc.vm.boot_timeout = 600
    dc.vm.network "private_network", bridge: HYPERV_SWITCH

    # Phase 1 : Installer AD DS et promouvoir en DC
    dc.vm.provision "shell", name: "install-adds", inline: <<-SHELL
      Install-WindowsFeature AD-Domain-Services -IncludeManagementTools -Verbose
      $secPass = ConvertTo-SecureString "#{SAFE_PASSWORD}" -AsPlainText -Force
      Install-ADDSForest `
        -DomainName "#{DOMAIN}" `
        -DomainNetBIOSName "#{NETBIOS}" `
        -SafeModeAdministratorPassword $secPass `
        -InstallDNS `
        -NoRebootOnCompletion `
        -Force
      Restart-Computer -Force
    SHELL

    # Phase 2 : Configurer AD après reboot
    dc.vm.provision "shell", name: "wait-ad", run: "always", inline: <<-SHELL
      for ($i = 0; $i -lt 30; $i++) {
        try { Get-ADDomain -ErrorAction Stop | Out-Null; break }
        catch { Start-Sleep 10 }
      }
    SHELL

    # Phase 3-6 : Population + Misconfigs + Audit + NXLog
    dc.vm.provision "shell", name: "populate-ad", path: "scripts/populate-ad.ps1"
    dc.vm.provision "shell", name: "inject-misconfigs", path: "scripts/inject-misconfigs.ps1"
    dc.vm.provision "shell", name: "inject-weak-passwords", path: "scripts/inject-weak-passwords.ps1"
    dc.vm.provision "shell", name: "configure-audit", path: "scripts/configure-audit.ps1"
    dc.vm.provision "shell", name: "install-nxlog", path: "scripts/install-nxlog.ps1"
  end

  # ════════════════════════════════════════════════════════════
  # WS01 — Workstation (Windows 10) — Simule l'activité
  # ════════════════════════════════════════════════════════════
  config.vm.define "ws01", autostart: true do |ws|
    ws.vm.box = "gusztavvargadr/windows-10"
    ws.vm.hostname = "WS01"

    ws.vm.communicator = "winrm"
    ws.winrm.username = "vagrant"
    ws.winrm.password = "vagrant"

    ws.vm.provider "hyperv" do |hv|
      hv.vmname = "StarParrot-WS01"
      hv.memory = 2048
      hv.maxmemory = 2048
      hv.cpus = 1
      hv.linked_clone = true
    end

    ws.vm.network "private_network", bridge: HYPERV_SWITCH

    # Joindre au domaine
    ws.vm.provision "shell", name: "join-domain", path: "scripts/join-domain.ps1",
      env: { "DC_IP" => DC_IP, "DOMAIN" => DOMAIN, "NETBIOS" => NETBIOS, "SAFE_PASSWORD" => SAFE_PASSWORD }

    # Simulateur d'activité (lancer manuellement)
    ws.vm.provision "shell", name: "activity-simulator", path: "scripts/simulate-activity.ps1",
      run: "never"
  end

  # ════════════════════════════════════════════════════════════
  # SRV01 — Windows Server 2025 (Member Server)
  # ════════════════════════════════════════════════════════════
  config.vm.define "srv01", autostart: false do |srv|
    srv.vm.box = "gusztavvargadr/windows-server-2025-standard"
    srv.vm.hostname = "SRV01"

    srv.vm.communicator = "winrm"
    srv.winrm.username = "vagrant"
    srv.winrm.password = "vagrant"

    srv.vm.provider "hyperv" do |hv|
      hv.vmname = "StarParrot-SRV01"
      hv.memory = 2048
      hv.maxmemory = 2048
      hv.cpus = 2
      hv.linked_clone = true
    end

    srv.vm.boot_timeout = 600
    srv.vm.network "private_network", bridge: HYPERV_SWITCH

    # Joindre au domaine
    srv.vm.provision "shell", name: "join-domain", path: "scripts/join-domain.ps1",
      env: { "DC_IP" => DC_IP, "DOMAIN" => DOMAIN, "NETBIOS" => NETBIOS, "SAFE_PASSWORD" => SAFE_PASSWORD }
  end

  # ════════════════════════════════════════════════════════════
  # WS02 — Windows 11 Workstation
  # ════════════════════════════════════════════════════════════
  config.vm.define "ws02", autostart: false do |ws2|
    ws2.vm.box = "gusztavvargadr/windows-11"
    ws2.vm.hostname = "WS02"

    ws2.vm.communicator = "winrm"
    ws2.winrm.username = "vagrant"
    ws2.winrm.password = "vagrant"

    ws2.vm.provider "hyperv" do |hv|
      hv.vmname = "StarParrot-WS02"
      hv.memory = 2048
      hv.maxmemory = 2048
      hv.cpus = 2
      hv.linked_clone = true
    end

    ws2.vm.boot_timeout = 600
    ws2.vm.network "private_network", bridge: HYPERV_SWITCH

    # Joindre au domaine
    ws2.vm.provision "shell", name: "join-domain", path: "scripts/join-domain.ps1",
      env: { "DC_IP" => DC_IP, "DOMAIN" => DOMAIN, "NETBIOS" => NETBIOS, "SAFE_PASSWORD" => SAFE_PASSWORD }
  end

end
