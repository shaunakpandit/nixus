# Every wallpaper in github.com/shaunakpandit/wallpapers, pinned by hash; themes pick them by name.
# The <color>-<dark|light>-<horizontal|vertical> sets fill 3840x2160 and 2160x3840 screens.
# To add one: bump rev, then add `name = fetch "<path>" "<hash>";` with the hash from
# `nix store prefetch-file <raw.githubusercontent.com url>`. Bumping rev keeps the other hashes valid.
{ fetchurl }:
let
  rev = "f3c85a4a56bd3c4547a928a42b13490f3046fc85";
  fetch =
    path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/shaunakpandit/wallpapers/${rev}/${path}";
      inherit hash;
    };
in
{
  cadetblue-dark-horizontal = fetch "Desktop/cadetblue_dark_horizontal.png" "sha256-Ngw3si/X/tn65hvAZrdEDjMHsYQvRMweMBbXLHEgNxY=";
  cadetblue-dark-vertical = fetch "Desktop/cadetblue_dark_vertical.png" "sha256-AvVBD0TJNazKPyzeN+8XhkE08IAT2J0jndoAjksB0EE=";
  cadetblue-light-horizontal = fetch "Desktop/cadetblue_light_horizontal.png" "sha256-zgo/CcIPLSqd8qnBHD8oSa8eSI1O8vfXNykSBdK7LpU=";
  cadetblue-light-vertical = fetch "Desktop/cadetblue_light_vertical.png" "sha256-SAHV8k4tL3PnWyBfvpYsE3L2Ard28L+2cdUEwZE1QKE=";
  darkgray-dark-horizontal = fetch "Desktop/darkgray_dark_horizontal.png" "sha256-7Igr7MriHZq9p78ZR6oaT2Wi0ZQMN8LjGZLJOZM7YPM=";
  darkgray-dark-vertical = fetch "Desktop/darkgray_dark_vertical.png" "sha256-j6/jFQVgvbBLndpgThRuozZ86dPGSEF+AUgpAPrznQ4=";
  darkgray-light-horizontal = fetch "Desktop/darkgray_light_horizontal.png" "sha256-sQJ1SR+9mYcegxS/2KAoIFapNs+fh08zzgX18ygYTVE=";
  darkgray-light-vertical = fetch "Desktop/darkgray_light_vertical.png" "sha256-w57tp1GdZw98cpVnbRdyXaYe1YYHAZecM5rc+xUqE8w=";
  darkorchid-dark-horizontal = fetch "Desktop/darkorchid_dark_horizontal.png" "sha256-rE4Dn3yVdg2/QxI5s6eHd77mr+sGNh4jPOdbv4L7um4=";
  darkorchid-dark-vertical = fetch "Desktop/darkorchid_dark_vertical.png" "sha256-LdePnugReY9d3Qt4/3imeXaXdqvKfE0RhorwmwrWiVo=";
  darkorchid-light-horizontal = fetch "Desktop/darkorchid_light_horizontal.png" "sha256-GV0rC1K1vLBv1DWiDKEG3jbfLI+Uzbqbz06uNZQuoNw=";
  darkorchid-light-vertical = fetch "Desktop/darkorchid_light_vertical.png" "sha256-X5XJsW6D9ycT+pMUutHzntLpmFHlbObXnYQYOwbQaF4=";
  darksalmon-dark-horizontal = fetch "Desktop/darksalmon_dark_horizontal.png" "sha256-Gghdf7R68kNhZ0OCtsYXrMomBMjMln5vy7KA+BjFvk0=";
  darksalmon-dark-vertical = fetch "Desktop/darksalmon_dark_vertical.png" "sha256-5egqCNN3oY87OxGjiwgt/sxVCyXqKAXadfUY7snkwGQ=";
  darksalmon-light-horizontal = fetch "Desktop/darksalmon_light_horizontal.png" "sha256-ocu8ihakyXwpi2pZYDFl/EW15U5euI6W8qOfIUjkZZ8=";
  darksalmon-light-vertical = fetch "Desktop/darksalmon_light_vertical.png" "sha256-ErckY1SaUizHz0OkbGqZ7JUcPQI4/ZPe8fRAlg7hptA=";
  darkslateblue-dark-horizontal = fetch "Desktop/darkslateblue_dark_horizontal.png" "sha256-UpNCdZdzfOALB9jjRhkI3OmmYK8XbstgZvq5tdPibX0=";
  darkslateblue-dark-vertical = fetch "Desktop/darkslateblue_dark_vertical.png" "sha256-UUxMEevJ34V/0+VoWIbM/NYgJMz8nBStGvrL1hgRWpM=";
  darkslateblue-light-horizontal = fetch "Desktop/darkslateblue_light_horizontal.png" "sha256-LqnePWB9IfVZJ/ubdqlhezVnsXOl4JrGK3eOE1gwbcs=";
  darkslateblue-light-vertical = fetch "Desktop/darkslateblue_light_vertical.png" "sha256-0t94nwClckfJuAimwSGPVqg29JobqBIrSd73VtScDS4=";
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
