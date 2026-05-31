{pkgs, ...}: let
  masterAddress = "k8s-master";
  masterIP = "192.168.1.19";
in {
  system.stateVersion = "25.11";

  networking.hostName = masterAddress;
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
    kubernetes-helm
    jq
  ];

  # ── Kubernetes ───────────────────────────────────────────────────────
  services.kubernetes = {
    roles = ["master" "node"];
    masterAddress = masterAddress;
    apiserverAddress = "https://${masterAddress}:6443";
    easyCerts = true;

    apiserver = {
      securePort = 6443;
      advertiseAddress = masterIP;
      allowPrivileged = true;
    };

    # Flannel CNI for pod networking
    flannel.enable = true;

    kubelet = {
      extraOpts = "--fail-swap-on=false";
    };

    addons.dns.enable = true;
  };

  # Resolve master hostname locally so kubelet/apiserver can find each other
  networking.extraHosts = ''
    ${masterIP} ${masterAddress}
  '';

  # ── Firewall ─────────────────────────────────────────────────────────
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22 # SSH
      6443 # Kubernetes API server
      2379 # etcd client
      2380 # etcd peer
      10250 # Kubelet API
      10257 # kube-controller-manager
      10259 # kube-scheduler
    ];
    allowedUDPPorts = [
      8472 # Flannel VXLAN
    ];
    # Allow all traffic within the cluster pod/service CIDRs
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
  programs.zsh = {
    enable = true;
    shellAliases = {
      k = "kubectl";
    };
  };

  users.users.admin = {
    isNormalUser = true;
    extraGroups = ["wheel"];
    shell = pkgs.zsh;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILXCv2fZAFJFiCYTqx/RXuFva2Tcm9fPqyMI6E8jFJvQ hachem@silver"
    ];
  };

  environment.sessionVariables = {
    KUBECONFIG = "/home/admin/.kube/config";
  };

  system.activationScripts.adminKubeconfig = let
    sed = "${pkgs.gnused}/bin/sed";
  in ''
    mkdir -p /home/admin/.kube

    cp /var/lib/kubernetes/secrets/cluster-admin.pem     /home/admin/.kube/cluster-admin.pem
    cp /var/lib/kubernetes/secrets/cluster-admin-key.pem /home/admin/.kube/cluster-admin-key.pem
    cp /var/lib/kubernetes/secrets/ca.pem                /home/admin/.kube/ca.pem

    ${sed} \
      -e 's|/var/lib/kubernetes/secrets/cluster-admin\.pem|/home/admin/.kube/cluster-admin.pem|g' \
      -e 's|/var/lib/kubernetes/secrets/cluster-admin-key\.pem|/home/admin/.kube/cluster-admin-key.pem|g' \
      -e 's|/var/lib/kubernetes/secrets/ca\.pem|/home/admin/.kube/ca.pem|g' \
      /etc/kubernetes/cluster-admin.kubeconfig > /home/admin/.kube/config

    chown -R admin:users /home/admin/.kube
    chmod 600 /home/admin/.kube/config /home/admin/.kube/*.pem
  '';

  security.sudo.wheelNeedsPassword = false;
}
