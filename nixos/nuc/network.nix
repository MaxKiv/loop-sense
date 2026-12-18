{
  inputs,
  config,
  username,
  hostname,
  pkgs,
  lib,
  sshPublicKeys,
  ...
}: {
  hardware.enableRedistributableFirmware = true;
  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom=NL
  '';

  networking.hostName = hostname;
  networking.networkmanager.enable = true;

  # Prevent host becoming unreachable on wifi after some time
  networking.networkmanager.wifi.powersave = false;

  networking.networkmanager.unmanaged = ["interface-name:eno1"];
  # networking.wireless.regdom = "NL"; # Fixes brcmfmac kernel error?

  # Set Nuc ip addr on eno1
  networking.interfaces.eno1.ipv4.addresses = [
    {
      address = "192.168.0.4";
      prefixLength = 24;
    }
  ];

  # DHCP server for the laptop on end0
  # This is used to make the Nuc hand out an ip to any connected device,
  # but leaves the devices connectivity otherwise unaffected
  services.dnsmasq = {
    enable = true;
    settings = {
      interface = "eno1";
      bind-interfaces = true;

      # Hand out addresses in same subnet, excluding .4
      dhcp-range = "192.168.0.50,192.168.0.150,255.255.255.0,12h";
    };
  };

  # Nuc should not do any ip forwarding,
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 0;
    "net.ipv6.conf.all.forwarding" = 0;
  };

  # set up wifi
  networking.networkmanager.ensureProfiles = {
    # You have to set up this yourself, it looks like:
    # cat;;;
    environmentFiles = ["/etc/secrets/wifi.env"];

    profiles = {
      # SMART wifi
      smart = {
        connection = {
          id = "home-wifi";
          type = "wifi";
          autoconnect = true;
        };
        wifi = {
          mode = "infrastructure";
          ssid = "$WIFI_SSID"; # picked up from wifi.env above
        };
        wifi-security = {
          key-mgmt = "wpa-psk";
          psk = "$WIFI_PSK"; # picked up from wifi.env above
        };
        ipv4.method = "auto";
        ipv6.method = "auto";
      };

      # Personal hotspot for troubleshooting
      hostspot = {
        connection = {
          id = "hotspot-wifi";
          type = "wifi";
          autoconnect = true;
        };
        wifi = {
          mode = "infrastructure";
          ssid = "$SPOT_SSID"; # picked up from wifi.env above
        };
        wifi-security = {
          key-mgmt = "wpa-psk";
          psk = "$SPOT_PSK"; # picked up from wifi.env above
        };
        ipv4.method = "auto";
        ipv6.method = "auto";
      };
    };
  };

  # Poke required holes in firewall
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [22 80 443];
    allowedUDPPorts = [53];
    # Frontend (nginx) is reachable over the local LAN (192.168.0.0/24 on eno1),
    # and over the tailnet (tailscale0 is trusted via services.tailscale.openFirewall).
    # The backend stays bound to 127.0.0.1:8000 and is reached through nginx's
    # /api/ reverse proxy, so port 8000 does not need to be exposed.
    interfaces.eno1 = {
      allowedTCPPorts = [80];
      allowedUDPPorts = [67]; # dnsmasq DHCP
    };
  };

  # Sneek a tail
  services.tailscale = {
    enable = true;
    # If the tailscale key is out of date regenerate one via
    # https://login.tailscale.com/admin/machines
    # authKeyFile = config.sops.secrets.tailscale-auth-keyfile.path;
    interfaceName = "tailscale0";
    # port = 41641;
    openFirewall = true;
    extraDaemonFlags = [
      "-no-logs-no-support"
    ];

    useRoutingFeatures = "client";
    # Let clients handle their own DNS, required for clients to stay connected when tailscale down
    # accept-routes required for bad eduroam/corpo dnssec
    extraSetFlags = [
      "--accept-dns=false"
      "--accept-routes=false"
    ];
  };
}
