{ config, lib, pkgs, inputs, ... }:

let
  # ═══════════════════════════════════════════════════════════════════════
  # POWER ADAPTER HOTPLUG — PCIe ASPM, CPU power limits, EPP, platform profile
  # ═══════════════════════════════════════════════════════════════════════
  #
  # AC detection: Mains-type online flags OR battery EC status. Two hardware
  # quirks on this ASUS make udev alone unreliable:
  #   1. ADP0's POWER_SUPPLY_ONLINE is stuck at 0 (ACPI AC driver always
  #      reports offline, even when charging).
  #   2. The kernel emits NO uevent for the Discharging→Charging transition,
  #      so AC plug-in is invisible to udev.
  # Battery status semantics: a battery is only "Discharging" while it is
  # actually powering the laptop. "Charging", "Full" and "Not charging"
  # (the EC state at the 80% charge cap) all mean AC is connected — so the
  # rule is "plugged in UNLESS the battery is Discharging".
  # The systemd timer below polls every 30s as a fallback (stamp-guarded,
  # writes only on state change).
  thermal-hotplug = pkgs.writeShellScript "thermal-hotplug" ''
    set -eu
    RAPL="/sys/devices/virtual/powercap/intel-rapl/intel-rapl:0"
    STAMP="/tmp/thermal-hotplug-state"

    on_ac=0
    for psu in /sys/class/power_supply/*/; do
      t="$(cat "$psu/type" 2>/dev/null || true)"
      if [ "$t" = "Mains" ] && [ "$(cat "$psu/online" 2>/dev/null)" = "1" ]; then
        on_ac=1
      elif [ "$t" = "Battery" ]; then
        st="$(cat "$psu/status" 2>/dev/null || true)"
        # Only "Discharging" means on battery; Charging/Full/"Not charging"
        # (80% charge cap) all mean AC is connected.
        [ "$st" != "Discharging" ] && on_ac=1
      fi
    done

    state="battery"
    [ "$on_ac" = "1" ] && state="ac"

    # Idempotency guard — poller runs every 30s; only act on transitions.
    # Also self-heal: if something external (e.g. asusd setting Performance,
    # which triggers the firmware 200W PL1 MSR write) overrode the profile
    # or power limit, re-apply ours.
    stamp="$(cat "$STAMP" 2>/dev/null || true)"
    prof="$(cat /sys/firmware/acpi/platform_profile 2>/dev/null || true)"
    pl1="$(cat "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true)"
    epp="$(cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference 2>/dev/null || true)"
    expect_prof="quiet"; expect_pl1="20000000"; expect_epp="power"
    [ "$state" = "ac" ] && { expect_prof="balanced"; expect_pl1="45000000"; expect_epp="balance_performance"; }
    if [ "$stamp" = "$state" ] && [ "$prof" = "$expect_prof" ] && \
       [ "$pl1" = "$expect_pl1" ] && [ "$epp" = "$expect_epp" ]; then
      exit 0
    fi

    if [ "$on_ac" = "1" ]; then
      echo performance       > /sys/module/pcie_aspm/parameters/policy
      echo 45000000          > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
      echo 115000000         > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
      echo balanced          > /sys/firmware/acpi/platform_profile 2>/dev/null || true
      # NOTE: intel_pstate HWP requires scaling_governor=powersave to allow
      # energy_performance_preference=balance_performance (governor=performance
      # locks EPP to 'performance' and returns EBUSY, causing 95°C idle temps).
      for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
        [ -f "$c" ] && echo powersave > "$c" || true
      done
      for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
        [ -f "$c" ] && echo balance_performance > "$c" || true
      done
    else
      echo powersupersave    > /sys/module/pcie_aspm/parameters/policy
      echo 20000000          > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
      echo 35000000          > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
      echo quiet             > /sys/firmware/acpi/platform_profile 2>/dev/null || true
      for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
        [ -f "$c" ] && echo powersave > "$c" || true
      done
      for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
        [ -f "$c" ] && echo power > "$c" || true
      done
    fi

    echo "$state" > "$STAMP"
    touch /tmp/power-supply-event
    chown gc:users /tmp/power-supply-event
  '';

  # Mouse hotplug — touch a flag file watched by the user systemd path unit
  # (auto-touchpad-instant) so the touchpad is disabled/enabled when an
  # external mouse is plugged/unplugged. udev only signals the change; the
  # user script does the actual detection + Hyprland device toggle.
  touchpad-mouse-hotplug = pkgs.writeShellScript "touchpad-mouse-hotplug" ''
    set -eu
    touch /tmp/mouse-event
    chown gc:users /tmp/mouse-event
  '';
in
{
  imports = [
    ./hardware-configuration.nix
    # home-manager and catppuccin are imported via flake.nix
  ];

  # Suppress catppuccin auto-enroll deprecation warning
  catppuccin.autoEnable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # HOME MANAGER — user config lives in home.nix
  # ═══════════════════════════════════════════════════════════════════════
  home-manager.users.gc = {
    imports = [
      ./home.nix
      inputs.catppuccin.homeModules.catppuccin
    ];
  };
  home-manager.backupFileExtension = "backup";

  # Lockscreen PAM service for hyprlock. Without this, hyprlock falls back to
  # the 'su' PAM stack (pam_rootok + pam_faillock + pam_unix likeauth
  # try_first_pass), which rejects the first unlock attempt — forcing a
  # reboot when locked out.
  security.pam.services.hyprlock = {};

  # ═══════════════════════════════════════════════════════════════════════
  # CONSOLE — Catppuccin Mocha TTY colors
  # ═══════════════════════════════════════════════════════════════════════
  console.colors = [
    "1e1e2e"  # 0  black        (Base)
    "f38ba8"  # 1  red          (Red)
    "a6e3a1"  # 2  green        (Green)
    "f9e2af"  # 3  yellow       (Yellow)
    "89b4fa"  # 4  blue         (Blue)
    "cba6f7"  # 5  magenta      (Mauve)
    "94e2d5"  # 6  cyan         (Teal)
    "cdd6f4"  # 7  white        (Text)
    "45475a"  # 8  bright black (Surface1)
    "f2cdcd"  # 9  bright red   (Flamingo)
    "a6e3a1"  # 10 bright green (Green)
    "fab387"  # 11 bright yellow(Peach)
    "74c7ec"  # 12 bright blue  (Sapphire)
    "f5c2e7"  # 13 bright magent(Pink)
    "89dceb"  # 14 bright cyan  (Sky)
    "b4befe"  # 15 bright white (Lavender)
  ];
  console.font = "${pkgs.terminus_font}/share/consolefonts/ter-u32n.psf.gz";
  # Use XKB config for virtual console keymap (layout, no swap — keyd handles that)
  console.useXkbConfig = true;

  # ═══════════════════════════════════════════════════════════════════════
  # KEYBOARD — evdev-level remap via keyd (works everywhere: Wayland, X11, TTY, Minecraft)
  # keyd swaps Caps Lock ↔ Escape at the kernel input layer, so ALL apps
  # see the correct keys regardless of whether they respect XKB options.
  # ═══════════════════════════════════════════════════════════════════════
  services.keyd = {
    enable = true;
    keyboards = {
      default = {
        ids = [ "*" ];
        settings = {
          main = {
            capslock = "esc";
            esc = "capslock";
            # keyd 2.6.0 normalizes unmapped right shift -> left shift; map both explicitly.
            leftshift = "leftshift";
            rightshift = "rightshift";
          };
        };
      };
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # BOOT
  # ═══════════════════════════════════════════════════════════════════════
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.systemd-boot.editor = false;
  boot.loader.timeout = 0;

  # Hibernation — resume from swapfile on root partition
  boot.resumeDevice = "/dev/disk/by-uuid/0e34ea3e-a813-4d7b-8b89-48b78b4fc5a9";

  # Suspend-then-hibernate: after 60 min in S3, auto-hibernate (S4) for zero drain.
  systemd.sleep.settings.Sleep.HibernateDelaySec = "60min";

  # Kernel parameters
  #   i8042.reset / kbdreset / atkbd.reset — fix keyboard after suspend/resume
  #   usbcore.autosuspend=-1 — prevent ASUS USB keyboard from disconnecting
  #   pcie_aspm.policy=powersupersave — aggressive PCIe power saving
  #   iwlwifi.power_save=1 — WiFi power saving
  #   i915.enable_guc=3 — enable GuC + HuC firmware for iGPU power management
  #   mem_sleep_default=deep — prefer S3 deep sleep over s2idle
  #   resume_offset=210616320 — physical offset of /swapfile for hibernation
  #   fbcon=nodefer — keep fbcon/fbdev active for TTY framebuffer apps (jfbview, fbterm)
  boot.kernelParams = [
    "quiet"
    "loglevel=3"
    "nowatchdog"
    "mitigations=off"
    "split_lock_detect=off"
    "i8042.reset=1"
    "i8042.kbdreset=1"
    "atkbd.reset=1"
    "usbcore.autosuspend=-1"
    "iwlwifi.power_save=1"
    "i915.enable_guc=3"
    "mem_sleep_default=deep"
    "resume_offset=210616320"
    "fbcon=nodefer"
  ];

  # Kernel modules — only kvm-intel at boot.
  # nvidia_uvm (and its dependency nvidia.ko) takes 35s to load at boot
  # and is only needed for CUDA workloads — auto-loads on demand.
  boot.kernelModules = lib.mkForce [ "kvm-intel" ];

  # Initrd — zstd decompresses ~4× faster than default on NVMe
  boot.initrd.compressor = "zstd";
  boot.initrd.compressorArgs = [ "-19" "-T0" ];

  # ═══════════════════════════════════════════════════════════════════════
  # NETWORKING
  # ═══════════════════════════════════════════════════════════════════════
  networking.hostName = "zephyrus";
  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Singapore";

  # ═══════════════════════════════════════════════════════════════════════
  # AUDIO
  # ═══════════════════════════════════════════════════════════════════════
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # USERS
  # ═══════════════════════════════════════════════════════════════════════
  programs.zsh.enable = true;
  users.defaultUserShell = pkgs.zsh;
  users.users.gc = {
    isNormalUser = true;
    extraGroups = [ "wheel" "video" ];  # video = /dev/fb0 for fbterm
  };

  # ═══════════════════════════════════════════════════════════════════════
  # FIRMWARE — needed for Intel microcode updates
  # ═══════════════════════════════════════════════════════════════════════
  hardware.enableRedistributableFirmware = true;

  # ═══════════════════════════════════════════════════════════════════════
  # GRAPHICS & NVIDIA
  # ═══════════════════════════════════════════════════════════════════════
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    # ── PRIME Offload ─────────────────────────────────────────────────
    prime = {
      offload.enable = true;
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };

    # ── Power Management ──────────────────────────────────────────────
    powerManagement = {
      enable = true;
      finegrained = true;
    };
    dynamicBoost.enable = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # BLUETOOTH
  # ═══════════════════════════════════════════════════════════════════════
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  # ═══════════════════════════════════════════════════════════════════════
  # HYPRLAND
  # ═══════════════════════════════════════════════════════════════════════
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland
    ];
    config.common.default = "*";
  };

  # ═══════════════════════════════════════════════════════════════════════
  # LOCATION
  # ═══════════════════════════════════════════════════════════════════════
  services.geoclue2.enable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # EDITOR — disable nano, neovim is in home-manager
  # ═══════════════════════════════════════════════════════════════════════
  programs.nano.enable = false;

  # ═══════════════════════════════════════════════════════════════════════
  # STEAM — gaming platform, enables 32-bit support + controller udev rules
  # Proton-GE for better game compatibility (media codecs, FSR, game-specific fixes)
  # ═══════════════════════════════════════════════════════════════════════
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };

  # ═══════════════════════════════════════════════════════════════════════
  # GAMESCOPE — micro-compositor for gaming on Wayland (frame pacing, FSR, HDR)
  # ═══════════════════════════════════════════════════════════════════════
  programs.gamescope.enable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # ASUS DAEMON — charge limits, fan curves, platform profiles
  # ═══════════════════════════════════════════════════════════════════════
  services.asusd = {
    enable = true;
  };

  # Override asusd balanced profile EPP from BalancePower → BalancePerformance.
  # asusd sets EPP based on platform_profile and was overriding our
  # balance_performance setting with BalancePower, keeping CPU in low-power
  # frequency mode even on AC. BalancePerformance lets the CPU clock up
  # when needed while still saving power at idle.
  # platform_profile_on_ac is Balanced (not Performance): Performance triggers
  # the firmware PL1=200W MSR write and, via linked EPP, forces EPP=performance
  # — both fight our own thermal services.
  #
  # mode = "0644" (NOT 0444): asusd opens this file read-WRITE to persist
  # config, and the asusctl unit drops all capabilities (CapabilityBoundingSet
  # empty, NoNewPrivileges) — root has no CAP_DAC_OVERRIDE, so a 0444 file
  # fails open(O_RDWR) with EACCES → asusd panics and crash-loops → the 80%
  # charge cap is never applied. 0644 lets owner-root write it back.
  environment.etc."asusd/asusd.ron" = {
    mode = "0644";
    text = ''
      (
          charge_control_end_threshold: 80,
          base_charge_control_end_threshold: 80,
          disable_nvidia_powerd_on_battery: true,
          ac_command: "",
          bat_command: "",
          platform_profile_linked_epp: true,
          platform_profile_on_battery: Quiet,
          change_platform_profile_on_battery: true,
          platform_profile_on_ac: Balanced,
          change_platform_profile_on_ac: true,
          profile_quiet_epp: Power,
          profile_balanced_epp: BalancePerformance,
          profile_custom_epp: Performance,
          profile_performance_epp: Performance,
          ac_profile_tunings: {},
          dc_profile_tunings: {
              Quiet: (
                  enabled: false,
                  group: {},
              ),
          },
          armoury_settings: {},
      )
    '';
  };

  # ═══════════════════════════════════════════════════════════════════════
  # THERMAL MANAGEMENT — adaptive CPU throttling for Intel laptops
  # ═══════════════════════════════════════════════════════════════════════
  services.thermald.enable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # TAILSCALE
  # ═══════════════════════════════════════════════════════════════════════
  services.tailscale.enable = true;
  services.tailscale.useRoutingFeatures = "client";

  # ═══════════════════════════════════════════════════════════════════════
  # AUTO UPGRADE — only attempt when plugged in
  # ═══════════════════════════════════════════════════════════════════════
  # Flake-based: the old channel path (nix-build '<nixpkgs/nixos>' + NIX_PATH
  # nixos-config) died with the flake migration and made nixos-upgrade.service
  # fail every boot ("nixos-config not found in Nix search path").
  system.autoUpgrade = {
    enable = true;
    allowReboot = false;
    flake = "github:ganddoffcha/nixos-config#zephyrus";
    # Persistent=no: a missed weekly trigger must NOT run nixos-rebuild at boot.
    # With the default persistent=true, every boot after a missed Monday 04:40
    # schedule fires a full `nixos-rebuild switch` (~6s wall clock, 247M mem,
    # network I/O) seconds after login. Upgrades still run weekly when the
    # laptop is on at the scheduled time.
    persistent = false;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # POWER ADAPTER HOTPLUG — instant trigger via udev + 30s poller fallback
  # ═══════════════════════════════════════════════════════════════════════
  services.udev.extraRules = ''
    # Power source change (plug/unplug, battery status change) → re-apply
    # thermal policy. Script self-detects AC — do NOT trust POWER_SUPPLY_ONLINE
    # (ADP0 online is stuck at 0 on this ASUS).
    SUBSYSTEM=="power_supply", ATTR{status}=="?*", RUN+="${thermal-hotplug}"
    SUBSYSTEM=="power_supply", ATTR{online}=="?*", RUN+="${thermal-hotplug}"

    # Mouse (external input device) plug/unplug → flag file → user path unit
    # re-evaluates touchpad auto-disable. Broad input add/remove so both USB
    # and Bluetooth mice trigger; the user script does precise detection.
    SUBSYSTEM=="input", ACTION=="add", RUN+="${touchpad-mouse-hotplug}"
    SUBSYSTEM=="input", ACTION=="remove", RUN+="${touchpad-mouse-hotplug}"
  '';

  # Poller fallback — the kernel emits no uevent for Discharging→Charging,
  # so AC plug-in is invisible to udev. Re-checks every 30s.
  systemd.services.thermal-hotplug-poll = {
    description = "Thermal power policy poller (fallback for flaky AC uevents)";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${thermal-hotplug}";
    };
  };

  systemd.timers.thermal-hotplug-poll = {
    description = "Poll thermal power policy every 30s";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "30s";
      OnUnitActiveSec = "30s";
    };
  };

  # ═══════════════════════════════════════════════════════════════════════
  # SWAP — zram (compressed RAM) + disk swap for hibernation
  # ═══════════════════════════════════════════════════════════════════════
  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };

  swapDevices = [
    {
      device = "/swapfile";
      size = 8192;
    }
  ];

  # ═══════════════════════════════════════════════════════════════════════
  # SYSTEM PACKAGES — minimal; user packages are in home.nix
  # ═══════════════════════════════════════════════════════════════════════
  nixpkgs.config.allowUnfree = true;
  environment.pathsToLink = [ "/share/wayland-sessions" ];
  environment.binsh = "${pkgs.dash}/bin/dash";
  environment.systemPackages = with pkgs; [
    # Only packages that are genuinely system-level or needed before
    # home-manager activation. Everything else lives in home.nix.
    curl
    psmisc
    rsync
  ];

  # ═══════════════════════════════════════════════════════════════════════
  # FIREWALL
  # ═══════════════════════════════════════════════════════════════════════
  networking.firewall.trustedInterfaces = [ "p2p-wl+" ];
  networking.firewall.allowedTCPPorts = [ ];
  networking.firewall.allowedUDPPorts = [ 5353 ];

  # ═══════════════════════════════════════════════════════════════════════
  # AVAHI (mDNS)
  # ═══════════════════════════════════════════════════════════════════════
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # ═══════════════════════════════════════════════════════════════════════
  # FONTS — subpixel rendering at system level, rest in home.nix
  # ═══════════════════════════════════════════════════════════════════════
  fonts.enableDefaultPackages = false;
  fonts.fontconfig.subpixel.rgba = "rgb";
  fonts.fontconfig.subpixel.lcdfilter = "default";

  # ═══════════════════════════════════════════════════════════════════════
  # INPUT METHOD
  # ═══════════════════════════════════════════════════════════════════════
  i18n.inputMethod = {
    type = "fcitx5";
    enable = true;
    fcitx5.waylandFrontend = true;
    fcitx5.addons = with pkgs; [
      fcitx5-mozc
      qt6Packages.fcitx5-chinese-addons
      fcitx5-table-extra
    ];
  };
  i18n.defaultLocale = "en_US.UTF-8";

  # ═══════════════════════════════════════════════════════════════════════
  # SSH
  # ═══════════════════════════════════════════════════════════════════════
  services.openssh.enable = true;

  # ═══════════════════════════════════════════════════════════════════════
  # LOGIND — lid-close → hibernate instead of suspend
  # ═══════════════════════════════════════════════════════════════════════
  services.logind.settings.Login.HandleLidSwitch = "hibernate";
  services.logind.settings.Login.HandleLidSwitchExternalPower = "hibernate";
  services.logind.settings.Login.HandleSuspendKey = "hibernate";

  # ═══════════════════════════════════════════════════════════════════════
  # SERVICE TUNING — delay non-critical services past boot
  # ═══════════════════════════════════════════════════════════════════════

  # nvidia-powerd (1.169s on critical path) — only needed after login
  systemd.services.nvidia-powerd = {
    after = lib.mkForce [ "multi-user.target" ];
    wantedBy = lib.mkForce [ "multi-user.target" ];
  };

  # asusd (1.199s on critical path) — fan curves, anime matrix, charge limits.
  # BIOS defaults are fine for the first 3s of graphical session.
  # WantedBy=graphical.target so it starts AFTER login (avoids cycle).
  systemd.services.asusd = {
    after = lib.mkForce [ "graphical.target" ];
    wantedBy = lib.mkForce [ "graphical.target" ];
  };

  # home-manager-gc (718ms on critical path) — garbage collection can wait.
  systemd.services.home-manager-gc = {
    after = lib.mkForce [ "multi-user.target" ];
    wantedBy = lib.mkForce [ "multi-user.target" ];
    # home-manager defaults Before=systemd-user-sessions.service, which is
    # itself ordered After=multi-user.target — combined with `after` above
    # this forms an ordering cycle that systemd breaks by deleting the
    # systemd-user-sessions start job, leaving the manager "degraded".
    # Force Before empty to break the cycle (deferral is still honored).
    before = lib.mkForce [];
  };

  # NetworkManager-wait-online (7.773s on critical path) — halts multi-user.target
  # and graphical.target waiting for IP association. NetworkManager connects
  # asynchronously in background; desktop session does not need to block on it.
  systemd.services.NetworkManager-wait-online.enable = false;

  # ═══════════════════════════════════════════════════════════════════════
  # CPU THERMAL MANAGEMENT — cap RAPL power limits + tune EPP
  #
  # i7-13620H (45W base / 115W max turbo). ASUS firmware sets PL1=200W
  # in performance mode which the laptop chassis cannot cool, causing
  # constant PROCHOT thermal throttling (125K+ events logged).
  #
  # KEY FINDING (2026-07-28): RAPL sysfs constraint_0_max_power_uw = 45W.
  # Writes above 45W are silently rejected by the kernel driver. The 80W
  # PL1 cap never worked — it was ignored. 45W is the hardware-enforced
  # sysfs maximum and matches the i7-13620H base TDP.
  #
  # Fix: PL1=45W (was 80W, silently rejected), PL2=115W, governor=powersave
  # on AC with EPP=balance_performance (governor=performance locks EPP to
  # 'performance' and returns EBUSY, causing 95°C idle temps). asusd balanced
  # profile EPP is BalancePerformance via environment.etc override below.
  # ═══════════════════════════════════════════════════════════════════════

  # Boot-time: set RAPL caps + governor + EPP based on AC status (before login)
  systemd.services.cpu-thermal-mgmt = {
    description = "Cap CPU power limits, set governor and EPP based on AC status";
    after = [ "multi-user.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      RAPL="/sys/devices/virtual/powercap/intel-rapl/intel-rapl:0"

      # Check if on AC power — Mains online OR battery EC status
      # (ADP0 online is stuck at 0 on this ASUS).
      on_ac=0
      for psu in /sys/class/power_supply/*/; do
        t="$(cat "$psu/type" 2>/dev/null || true)"
        if [ "$t" = "Mains" ] && [ "$(cat "$psu/online" 2>/dev/null)" = "1" ]; then
          on_ac=1
        elif [ "$t" = "Battery" ]; then
          st="$(cat "$psu/status" 2>/dev/null || true)"
          # Only "Discharging" means on battery; Charging/Full/"Not charging"
          # (80% charge cap) all mean AC is connected.
          [ "$st" != "Discharging" ] && on_ac=1
        fi
      done

      if [ "$on_ac" = "1" ]; then
        # AC: gaming-ready — PL1=45W (RAPL sysfs max), PL2=115W, HWP balance_performance
        echo 45000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 115000000 > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo balanced  > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo balance_performance > "$c" || true
        done
      else
        # Battery: max life — PL1=20W, quiet profile, powersave governor
        echo 20000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 35000000  > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo quiet     > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo power > "$c" || true
        done
      fi
    '';
  };

  # Post-login: re-apply RAPL caps + governor + EPP (after asusd + graphical).
  # asusd sets platform_profile_on_ac=Balanced now (see asusd.ron), so it no
  # longer fights us; this still re-asserts the same caps as a guard against
  # any profile re-application racing the firmware power-limit write.
  systemd.services.cpu-thermal-profile = {
    description = "Re-apply CPU thermal caps after asusd starts";
    after = [ "asusd.service" "graphical.target" ];
    wantedBy = [ "graphical.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      RAPL="/sys/devices/virtual/powercap/intel-rapl/intel-rapl:0"

      # Mains online OR battery EC status (ADP0 online stuck at 0 on ASUS).
      on_ac=0
      for psu in /sys/class/power_supply/*/; do
        t="$(cat "$psu/type" 2>/dev/null || true)"
        if [ "$t" = "Mains" ] && [ "$(cat "$psu/online" 2>/dev/null)" = "1" ]; then
          on_ac=1
        elif [ "$t" = "Battery" ]; then
          st="$(cat "$psu/status" 2>/dev/null || true)"
          # Only "Discharging" means on battery; Charging/Full/"Not charging"
          # (80% charge cap) all mean AC is connected.
          [ "$st" != "Discharging" ] && on_ac=1
        fi
      done

      if [ "$on_ac" = "1" ]; then
        # Re-cap PL1 after asusd may have triggered firmware 200W override
        echo 45000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 115000000 > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo balanced  > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo balance_performance > "$c" || true
        done
      else
        echo 20000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 35000000  > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo quiet     > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo power > "$c" || true
        done
      fi
    '';
  };

  # Re-apply thermal caps on resume from suspend/hibernate
  systemd.services.cpu-thermal-mgmt-resume = {
    description = "Re-apply CPU thermal caps after resume";
    after = [ "sleep.target" ];
    wantedBy = [ "sleep.target" ];
    serviceConfig = {
      Type = "oneshot";
    };
    script = ''
      RAPL="/sys/devices/virtual/powercap/intel-rapl/intel-rapl:0"

      # Mains online OR battery EC status (ADP0 online stuck at 0 on ASUS).
      on_ac=0
      for psu in /sys/class/power_supply/*/; do
        t="$(cat "$psu/type" 2>/dev/null || true)"
        if [ "$t" = "Mains" ] && [ "$(cat "$psu/online" 2>/dev/null)" = "1" ]; then
          on_ac=1
        elif [ "$t" = "Battery" ]; then
          st="$(cat "$psu/status" 2>/dev/null || true)"
          # Only "Discharging" means on battery; Charging/Full/"Not charging"
          # (80% charge cap) all mean AC is connected.
          [ "$st" != "Discharging" ] && on_ac=1
        fi
      done

      if [ "$on_ac" = "1" ]; then
        echo 45000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 115000000 > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo balanced  > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo balance_performance > "$c" || true
        done
      else
        echo 20000000  > "$RAPL/constraint_0_power_limit_uw" 2>/dev/null || true
        echo 35000000  > "$RAPL/constraint_1_power_limit_uw" 2>/dev/null || true
        echo quiet     > /sys/firmware/acpi/platform_profile 2>/dev/null || true
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          [ -f "$c" ] && echo powersave > "$c" || true
        done
        for c in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
          [ -f "$c" ] && echo power > "$c" || true
        done
      fi
    '';
  };

  # ═══════════════════════════════════════════════════════════════════════
  # NIX SETTINGS & OPTIMIZATIONS
  # ═══════════════════════════════════════════════════════════════════════
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "@wheel" ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  nix.optimise.automatic = true;

  # NIX-LD — run generic FHS dynamically-linked binaries (uv-managed Python,
  # manylinux wheels like PyTorch) that look for /lib64/ld-linux-x86-64.so.2.
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib   # libgomp, libstdc++, libgcc_s — required by PyTorch
    zlib
  ];

  # ═══════════════════════════════════════════════════════════════════════
  # SECURITY & SUDO
  # ═══════════════════════════════════════════════════════════════════════
  security.sudo.wheelNeedsPassword = false;

  system.stateVersion = "24.11";
}
