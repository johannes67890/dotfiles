{ pkgs, ... }:
{
  home.stateVersion = "26.05";

  # Host-specific packages only; the common list is in home/shared/packages.nix.
  home.packages = with pkgs; [
    # --- JetBrains ---
    intellij-idea
    jetbrains-gateway
  ];

  # Speaker tuning, loaded into EasyEffects at login.
  services.easyeffects = {
    enable = true;
    extraPresets.FW13SpeakersV2-Loudness =
      builtins.fromJSON (builtins.readFile ./assets/FW13SpeakersV2-Loudness.json);
    # Not `preset = "..."`: that uses --load-preset, which 8.x ignores on a fresh start.
    preset.output = "FW13SpeakersV2-Loudness";
    # The systemd service starts it; the app's own autostart would race it.
    settings.Window.autostartOnLogin = false;
  };
}
