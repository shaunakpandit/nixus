# Every wallpaper in github.com/shaunakpandit/wallpapers, pinned by hash; themes pick them by name.
# The <color>-<dark|light>-<horizontal|vertical> sets fill 3840x2160 and 2160x3840 screens.
# To add one: bump rev, then add `name = fetch "<path>" "<hash>";` with the hash from
# `nix store prefetch-file <raw.githubusercontent.com url>`. Bumping rev keeps the other hashes valid.
{ fetchurl }:
let
  rev = "d96d0627b0c1bb712a542a1fbec89d085325b0b3";
  fetch =
    path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/shaunakpandit/wallpapers/${rev}/${path}";
      inherit hash;
    };
in
{
  cadetblue-dark-horizontal = fetch "Desktop/cadetblue_dark_horizontal.png" "sha256-vQsLUzvyFW7W12fhYwyua9uyvxh1EWTGbBBdHe85jFE=";
  cadetblue-dark-vertical = fetch "Desktop/cadetblue_dark_vertical.png" "sha256-UC0m3Vk+WeHWn+iBK+Srv+F5IIACJi7kaMfIXNKTOvY=";
  cadetblue-light-horizontal = fetch "Desktop/cadetblue_light_horizontal.png" "sha256-4q8g4235D3IA9Jlw1Se0q8XczHw+OQ2ahpyNGNZZlEE=";
  cadetblue-light-vertical = fetch "Desktop/cadetblue_light_vertical.png" "sha256-XkmkS2jj9gw+lKhn3ZzWQA+ZAsGFhBbBnya/NnCe8VE=";
  darkgray-dark-horizontal = fetch "Desktop/darkgray_dark_horizontal.png" "sha256-2AVzG5srLdh9UM9Y1821b204II9E++C88pdJ4B8wG04=";
  darkgray-dark-vertical = fetch "Desktop/darkgray_dark_vertical.png" "sha256-/cvL0x7+MdbS9zzUBYj14cKvKwz1NwVR+0bf7C2hErY=";
  darkgray-light-horizontal = fetch "Desktop/darkgray_light_horizontal.png" "sha256-ynLCQMQ69t/5v2gbISSKGxyx4gizSdMiawnudVway8g=";
  darkgray-light-vertical = fetch "Desktop/darkgray_light_vertical.png" "sha256-QYeCXJnQZYb7N2RmullWFiW7pi2bpnziMAh3Tclzc8A=";
  darkorchid-dark-horizontal = fetch "Desktop/darkorchid_dark_horizontal.png" "sha256-JAhe+4u74HEJXNhjRrKJhOFZOi7LLUGqZqNAn71J38c=";
  darkorchid-dark-vertical = fetch "Desktop/darkorchid_dark_vertical.png" "sha256-ZAT2in8KqIiagvg6RchzzRd3RunW/u8PYBfQTzhtIqU=";
  darkorchid-light-horizontal = fetch "Desktop/darkorchid_light_horizontal.png" "sha256-yMFx2iQbzrDXLPJVHHrvMRbRvxYouUkEbUsVSuMAWJ8=";
  darkorchid-light-vertical = fetch "Desktop/darkorchid_light_vertical.png" "sha256-V6AO7lfau7osImuqvU7pjdBS/T/aJ8aczsEw9EQa/ck=";
  darksalmon-dark-horizontal = fetch "Desktop/darksalmon_dark_horizontal.png" "sha256-Karra3EI1AtAIqwxz7Q16YeKxLZgBi7mlxLML1FEPkE=";
  darksalmon-dark-vertical = fetch "Desktop/darksalmon_dark_vertical.png" "sha256-MojnT5I0+S8B7J6kX+yodukdvFTjoYTr8Fg73kpVDgY=";
  darksalmon-light-horizontal = fetch "Desktop/darksalmon_light_horizontal.png" "sha256-ML9ZSKo1ONmyO1rtcq/LamGNzQ/HjQm5iPhfnFMwwxg=";
  darksalmon-light-vertical = fetch "Desktop/darksalmon_light_vertical.png" "sha256-U5jXOBnVKOjYg4vlrFf6FSR4zkTG00u74AsYu5VATBM=";
  darkslateblue-dark-horizontal = fetch "Desktop/darkslateblue_dark_horizontal.png" "sha256-GxZ0d/zbc0sGscNRdIeJ6DGmHZ09gpJo9DbNHfsNoZY=";
  darkslateblue-dark-vertical = fetch "Desktop/darkslateblue_dark_vertical.png" "sha256-efaJIWSiafIL/DVawzhfxmfYyIPYUSg9iPk8+fnlW6g=";
  darkslateblue-light-horizontal = fetch "Desktop/darkslateblue_light_horizontal.png" "sha256-LxhjirtRGNgDQmUdvjLrhDJGU3Y/Z37f2qgQFxWZ23Q=";
  darkslateblue-light-vertical = fetch "Desktop/darkslateblue_light_vertical.png" "sha256-HooyFVtQXnzfgVeaqlCltIwxNmoFJ0atZPmGYY2/Uu4=";
  goldenrod-dark-horizontal = fetch "Desktop/goldenrod_dark_horizontal.png" "sha256-X/SMrGotoL6mPMo038i5i6jGerWYJPCKbkK6CZcCmo4=";
  goldenrod-dark-vertical = fetch "Desktop/goldenrod_dark_vertical.png" "sha256-u7MbSe2q3MiRUws/KquCyxcuME+QvInowTZH89p2i2M=";
  goldenrod-light-horizontal = fetch "Desktop/goldenrod_light_horizontal.png" "sha256-OB2vxpiy44JzHOvD/ETfr5A54AGUuHIddyrnG4ouTFs=";
  goldenrod-light-vertical = fetch "Desktop/goldenrod_light_vertical.png" "sha256-HUl+d06wW+KRhqmxd1WSi3govfrE1M2cmhKdHQHyEj4=";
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
