{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos.hyperberry-network = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      by = config.by.host-constants;
    in
    {
      age.secrets.wg0-key = {
        file = "${inputs.agenix-secrets}/agenix/wireguard/001-key.age";
      };

      networking = {
        hostName = "hyperberry";
        useDHCP = true;
        enableIPv6 = true;
        # ...nameservers are handled by the DNS aspect.
        firewall = {
          enable = true;
          checkReversePath = "loose";
          allowedTCPPorts = [
            22
            3022
            8000
          ];
          interfaces."br0".allowedTCPPorts = [
            11434 # ollama
          ];
          interfaces."tailscale0".allowedTCPPorts = [
            8080 # jenkins
            8081
            8082
            8083
            8084
            80
            443
          ];
        };
        interfaces."${by.hardware.interfaces.ethernet}" = {
          useDHCP = lib.mkForce true;
          ipv4.addresses = [{
            # Jasmine Rice: 2-20 are safe.
            # DHCP pool is 21-249.
            address = "192.168.13.10";
            prefixLength = 24;
          }];
        };
        # Don't define defaultGateway, we pick it up from DHCP.
      };

      systemd.network.enable = true;
      networking.useNetworkd = true;

      networking.nftables = {
        enable = true;
        tables."hyperberry" = {
          family = "inet";
          content = ''
            chain forward {
              type filter hook forward priority -1; policy accept;
              # Block br1 from reaching ethernet directly (must use WireGuard)
              iifname "br1" oifname "${by.hardware.interfaces.ethernet}" drop
              # Allow br1 <-> wg0
              iifname "br1" oifname "wg0" accept
              iifname "wg0" oifname "br1" ct state established,related accept
            }

            chain postrouting {
              type nat hook postrouting priority 100;
              oifname "wg0" ip saddr 10.0.9.0/24 masquerade
            }
          '';
        };
      };

      networking.wg-quick.interfaces."wg0" =
        let
          ip = "${pkgs.iproute2}/bin/ip";
          nft = lib.getExe pkgs.nftables;
          git-secrets = config.by.git-secrets.wireguard."001";
          br1-subnet = "10.0.9.0/24";
        in
        {
          table = "off";
          inherit (git-secrets) address;
          peers = [
            {
              inherit (git-secrets) endpoint publicKey;
              allowedIPs = [ "0.0.0.0/0" "::/0" ];
            }
          ];
          privateKeyFile = config.age.secrets.wg0-key.path;
          postUp = ''
            # Policy routing: send br1 subnet traffic via wg0
            ${ip} route replace ${br1-subnet} dev br1 table 51820
            ${ip} route replace default dev wg0 table 51820
            ${ip} rule add from ${br1-subnet} table 51820 priority 100
          '';
          postDown = ''
            ${ip} rule del from ${br1-subnet} table 51820 priority 100 || true
            ${ip} route del default dev wg0 table 51820 || true
            ${ip} route del ${br1-subnet} dev br1 table 51820 || true
          '';
        };

      systemd.services."wg-quick-wg0".after = [ "sys-devices-virtual-net-br1.device" ];

      # Configure bridge for MicroVMs
      systemd.network.netdevs."br0" = {
        netdevConfig = {
          Name = "br0";
          Kind = "bridge";
        };
      };

      systemd.network.netdevs."br1" = {
        netdevConfig = {
          Name = "br1";
          Kind = "bridge";
        };
      };

      systemd.network.networks."10-add-interfaces-to-br0" = {
        matchConfig.Name = [
          "vm-*"
        ];
        networkConfig = {
          Bridge = "br0";
        };
      };

      systemd.network.networks."20-add-interfaces-to-br1" = {
        matchConfig.Name = [
          "vx-*"
        ];
        networkConfig = {
          Bridge = "br1";
        };
      };

      systemd.network.networks."30-configure-gateway-for-br0" = {
        matchConfig.Name = "br0";
        networkConfig = {
          Address = [ "10.0.0.1/24" ];
          DHCPServer = true;
          IPv6SendRA = true;
        };
      };

      systemd.network.networks."40-configure-gateway-for-br1" = {
        matchConfig.Name = "br1";
        networkConfig = {
          Address = [ "10.0.9.1/24" ];
          DHCPServer = true;
          IPv6SendRA = true;
          ConfigureWithoutCarrier = true;
        };
      };

      # Allow internet access for VMs
      networking.nat = {
        enable = true;
        externalInterface = by.hardware.interfaces.ethernet;
        internalInterfaces = [ "br0" ];
      };

      services.tailscale = {
        enable = true;
      };
    });
}
