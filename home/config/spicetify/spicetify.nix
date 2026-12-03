# Spotify themed with Spicetify: the "text" theme in black & white with Spotify
# green for active state, after
# https://github.com/43PR/dotfiles (.config/spicetify). Installs Spotify itself,
# so don't add pkgs.spotify anywhere else.
{ pkgs, inputs, ... }:
let
  spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in
{
  programs.spicetify = {
    enable = true;

    theme = spicePkgs.themes.text // {
      # Their tweaks on top of upstream user.css (appended, so these win).
      additionalCss = ''
        :root {
          --font-family: "FiraCode Nerd Font", monospace;
          --font-size: 15px;
          --line-height: 1.4;
          --font-size-lyrics: 24px;
          --display-header-image: block;
          --display-tracklist-image: block;
          --border-radius: 4px;
          --border-style: dashed;
        }
        .spotify__container--is-desktop.spotify__os--is-linux .Root__globalNav {
          margin: 1px 0 0;
        }
        .encore-dark-theme,
        .encore-dark-theme .encore-base-set {
          --background-highlight: var(--spice-main);
          --background-press: var(--spice-main);
          --background-elevated-press: var(--spice-main);
          --background-tinted-base: var(--spice-main);
          --background-tinted-highlight: var(--spice-main);
          --background-tinted-press: var(--spice-main);
        }
        /* panes are dark grey (main), the gaps between them pure black */
        .Root__top-container {
          background-color: #000000;
        }
        /* hover: white outline instead of grey fill */
        .main-trackList-trackListRow:focus-within,
        .main-trackList-trackListRow:hover,
        .main-contextMenu-menuItemButton:hover,
        .main-contextMenu-menuItemButton:not([aria-checked="true"]):focus,
        .main-card-card:hover,
        .main-card-card[data-context-menu-open="true"] {
          background-color: var(--spice-main) !important;
          border: 1px solid #ffffff !important;
        }
        [class*="listRow-isInteractive"]:hover,
        [class*="listRow-isInteractive"]:hover::after {
          background-color: var(--spice-main) !important;
        }
        /* panes keep their dim border on hover */
        .Root__globalNav:hover,
        .main-yourLibraryX-entryPoints:hover,
        .Root__main-view:hover,
        .main-nowPlayingBar-container:hover,
        .Root__right-sidebar:has(aside:not(:empty)):hover {
          border-color: var(--spice-border-inactive);
        }
        /* connect bar (Jam / device): upstream draws it at 25% opacity in
           #555 with a difference blend over the progress bar; make it solid */
        .main-connectBar-connectBar {
          opacity: 1;
          mix-blend-mode: normal;
          background-color: var(--spice-main) !important;
        }
        .main-connectBar-connectBar span {
          color: var(--spice-text);
        }
        .main-connectBar-connectBar svg {
          fill: var(--spice-text);
        }
        .player-controls__buttons,
        .main-nowPlayingBar-extraControls {
          opacity: 1;
        }
        /* enabled toggles (shuffle, repeat, lyrics, queue, connect...) in Spotify green */
        .player-controls__buttons button:is([aria-checked="true"], [aria-checked="mixed"]),
        .player-controls__buttons button:is([aria-checked="true"], [aria-checked="mixed"]) > span,
        .main-nowPlayingBar-extraControls button[data-active="true"] {
          color: var(--spice-button-active) !important;
        }
        /* elapsed / total time: upstream blends it over the bar, which is unreadable */
        .playback-bar__progress-time-elapsed,
        .main-playbackBarRemainingTime-container {
          mix-blend-mode: normal;
          color: var(--spice-subtext);
        }
        /* bigger shuffle / prev / play / next / repeat glyphs (the theme draws them as text) */
        .player-controls__buttons :is(
            [data-testid="control-button-shuffle"],
            [data-testid="control-button-skip-back"],
            [data-testid="control-button-playpause"],
            [data-testid="control-button-skip-forward"],
            [data-testid="control-button-repeat"]
          ) span::after {
          font-size: 22px;
        }
      '';
    };

    # "Monochrome" from their color.ini
    customColorScheme = {
      accent = "FFFFFF";
      accent-active = "1ED760"; # Spotify green: playing track, progress, saved, toggles on
      accent-inactive = "121212";
      banner = "FFFFFF";
      border-active = "333333";
      border-inactive = "2a2a2a";
      header = "808080";
      highlight = "999999";
      main = "171717"; # Ghostty background (Night Lion V2)
      notification = "FFFFFF";
      notification-error = "e22134";
      subtext = "B3B3B3"; # dimmer secondary text (artists, album meta) for hierarchy
      text = "FFFFFF";
    };
  };
}
