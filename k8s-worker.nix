{pkgs, ...}: let
  masterAddress = "k8s-master";
  masterIP = "192.168.1.19";
in {
  system.stateVersion = "25.11";

  networking.hostName = "k8s-worker";
  time.timeZone = "UTC";

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    trusted-users = ["root" "@wheel"];
  };

  environment.systemPackages = with pkgs; [
    vim
    git
    htop
    curl
    kubectl
    jq
  ];

  # ── Kubernetes ───────────────────────────────────────────────────────
  services.kubernetes = {
    roles = ["node"];
    masterAddress = masterAddress;
    easyCerts = true;

    kubelet = {
      extraOpts = "--fail-swap-on=false";
    };
  };

  # Resolve master hostname so kubelet can reach the API server
  networking.extraHosts = ''
    ${masterIP} ${masterAddress}
  '';

  # ── Firewall ─────────────────────────────────────────────────────────
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22 # SSH
      10250 # Kubelet API (master → worker health checks)
      30000 # NodePort range start
    ];
    allowedTCPPortRanges = [
      {
        from = 30000;
        to = 32767;
      } # NodePort services
    ];
    allowedUDPPorts = [
      8472 # Flannel VXLAN
    ];
    extraCommands = ''
      iptables -A INPUT -s 10.244.0.0/16 -j ACCEPT
      iptables -A INPUT -s 10.96.0.0/12 -j ACCEPT
    '';
  };

  # ── OpenSSH ──────────────────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # ── User ─────────────────────────────────────────────────────────────
  users.users.admin = {
    isNormalUser = true;
    extraGroups = ["wheel"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILXCv2fZAFJFiCYTqx/RXuFva2Tcm9fPqyMI6E8jFJvQ hachem@silver"
    ];
  };

  security.sudo.wheelNeedsPassword = false;
}
