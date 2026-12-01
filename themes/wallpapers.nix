# Every wallpaper in github.com/shaunakpandit/wallpapers, pinned by hash; themes pick them by name.
# To add one: bump rev, then add `name = fetch "<path>" "<hash>";` with the hash from
# `nix store prefetch-file <raw.githubusercontent.com url>`. Bumping rev keeps the other hashes valid.
{ fetchurl }:
let
  rev = "fda83fe4f4971b37597e8873adea033710e40cf2";
  fetch =
    path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/shaunakpandit/wallpapers/${rev}/${path}";
      inherit hash;
    };
in
{
  dome = fetch "Desktop/dome.jpeg" "sha256-oadvg41KUm3QHDHwYdiB7tcqLmDpNoBejuEhEd2qc0g=";
  glass = fetch "Desktop/glass.jpeg" "sha256-l48GwOEiRBIeE82mhjFFjD5m0EFzcPZ4sgYUkB/WMvY=";
  roof = fetch "Desktop/roof.jpeg" "sha256-Iqb8shFlSiZU/RZNEjV/9nTXvLvMMZx7pCW2gciVuNU=";
  shiri = fetch "Desktop/shiri.jpeg" "sha256-zN70Fhh1A4DGIk2ijZhbae/biNDpizf30D05i+hb+pE=";
  shiri2 = fetch "Desktop/shiri2.JPG" "sha256-+QgSeOFptkGQvpKtQv/HCjV7uDHbZ4Tiz+SibG30d0I=";
  solar = fetch "Desktop/solar.png" "sha256-ODnX+uRx+jLXdtKL/WuutryzjgYrHEkYQTi2C8mizb0=";
  solar-red = fetch "Desktop/solar-red.png" "sha256-CND/+qIZsuvQbSyPVjj+VV/iTmkEs5MNTsI+x9LMkUA=";
  svddenDeath = fetch "Desktop/SvddenDeathBackground.png" "sha256-0CPzT+9rgRXAwZFA/fHkAWc6vuztZMd6IXBe1Ig7pXY=";
  svddenDeathSkinny = fetch "Desktop/SvddenDeathBackgroundSkinny.png" "sha256-PCiiNuRtNaVDJBZFh0znxUbADX/Wd3j0+xOnkoiWXNw=";
}
