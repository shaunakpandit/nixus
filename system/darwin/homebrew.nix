# Homebrew, only for the macOS apps nixpkgs can't build; everything else comes from nixpkgs.
# Features add to homebrew.casks. Every rebuild uninstalls any formula, cask or tap not listed
# (app data in ~/Library is kept), so install things here, never with `brew install`.
{
  homebrew = {
    enable = true;
    onActivation = {
      cleanup = "uninstall";
      # Casks update themselves or with `brew upgrade`, not on every rebuild.
      autoUpdate = false;
      upgrade = false;
    };
    global.autoUpdate = false;
  };
}
