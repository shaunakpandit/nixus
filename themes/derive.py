"""Derive theme colors from black-metal-immortal's structure: three accents, grays everywhere else.

To add a theme: add a `show(...)` call at the bottom, run `python3 themes/derive.py`, and paste its
blocks into themes/<name>.nix (`scheme`, and the black-metal plugin's `nvim.options.colors`).
Rerunning reproduces the colors of every theme listed at the bottom.

  negate  immortal's (or a derived theme's) lightness negative on a light background (lightmetal-*)
  slim    immortal's grays moved onto another theme's neutrals, plus its accents (*-slim)
  swap    immortal with only its accents replaced (darkmetal-*)
  turn    proton's accents with their hue turned onto another brand color (darkmetal-*)
"""

import colorsys

# black-metal-immortal: its base16 scheme, and the nvim plugin palette with themes/black-metal-immortal.nix's overrides.
IMMORTAL_BASE16 = dict(
    base00="000000", base01="121212", base02="222222", base03="333333",
    base04="999999", base05="C1C1C1", base06="999999", base07="C1C1C1",
    base08="5F8787", base09="AAAAAA", base0A="556677", base0B="7799BB",
    base0C="AAAAAA", base0D="888888", base0E="999999", base0F="444444",
)
IMMORTAL_NVIM = dict(
    alt="5E77A3", alt_bg="1B161F", bg="000000", comment="505050", constant="AAAAAA",
    fg="C1C1C1", func="888888", keyword="999999", line="000000", number="AAAAAA",
    operator="9B99A3", property="C1C1C1", string="7799BB", type="556677", visual="333333",
    diag_red="C48282", diag_blue="999999", diag_yellow="E8B589", diag_green="B4D4CF",
)
# Accents: the colors a derived theme picks itself. base08, base0A and base0B take alt, type and string.
ACCENT_BASE16 = {"base08": "alt", "base0A": "type", "base0B": "string"}
ACCENTS = {"alt", "string", "type", "diag_red", "diag_blue", "diag_yellow", "diag_green"}
NEUTRALS = ["base00", "base01", "base02", "base03", "base04", "base05"]


def rgb(hex_color):
    return [int(hex_color[index : index + 2], 16) for index in (0, 2, 4)]


def hex_of(channels):
    return "".join(f"{round(max(0, min(255, channel))):02X}" for channel in channels)


def lightness(hex_color):
    return colorsys.rgb_to_hls(*[channel / 255 for channel in rgb(hex_color)])[1]


def negate_color(hex_color, background):
    """Keep hue and saturation; lightness L becomes L_bg * (1 - L), so black lands on `background`."""
    hue, own_lightness, saturation = colorsys.rgb_to_hls(*[channel / 255 for channel in rgb(hex_color)])
    rgb_fraction = colorsys.hls_to_rgb(hue, lightness(background) * (1 - own_lightness), saturation)
    return hex_of(channel * 255 for channel in rgb_fraction)


def regray(hex_color, neutrals):
    """Place an immortal gray between the target's neutrals where it sits between immortal's."""
    value = sum(rgb(hex_color)) / 3
    points = sorted((sum(rgb(IMMORTAL_BASE16[slot])) / 3, rgb(neutrals[slot])) for slot in NEUTRALS)
    low, low_color = next(point for point in reversed(points) if point[0] <= value)
    high, high_color = next((point for point in points if point[0] >= value), points[-1])
    fraction = 0 if high == low else (value - low) / (high - low)
    return hex_of(start + (end - start) * fraction for start, end in zip(low_color, high_color))


def swap(accents, base16=IMMORTAL_BASE16, nvim=IMMORTAL_NVIM):
    return (
        {slot: accents[ACCENT_BASE16[slot]] if slot in ACCENT_BASE16 else color for slot, color in base16.items()},
        {key: accents.get(key, color) for key, color in nvim.items()},
    )


def slim(neutrals, accents):
    return swap(
        accents,
        {slot: regray(color, neutrals) for slot, color in IMMORTAL_BASE16.items()},
        {key: regray(color, neutrals) for key, color in IMMORTAL_NVIM.items()},
    )


def negate(background, colors=(IMMORTAL_BASE16, IMMORTAL_NVIM)):
    base16, nvim = colors
    return (
        {slot: negate_color(color, background) for slot, color in base16.items()},
        {key: negate_color(color, background) for key, color in nvim.items()},
    )


PROTON_BRAND = "6D4AFF"
PROTON_ACCENTS = dict(alt="C486CB", string="B39FFB", type="8B57F2")


def hls(hex_color):
    return colorsys.rgb_to_hls(*[channel / 255 for channel in rgb(hex_color)])


def turn(hex_color, brand):
    """Turn a proton color's hue by as much as `brand` sits from Proton's purple; keep lightness and saturation."""
    hue, own_lightness, saturation = hls(hex_color)
    turned_hue = (hue + hls(brand)[0] - hls(PROTON_BRAND)[0]) % 1
    return hex_of(channel * 255 for channel in colorsys.hls_to_rgb(turned_hue, own_lightness, saturation))


def show(name, colors, nvim_overrides={}, extra={}):
    base16, nvim = colors
    print(f"# {name}\nscheme = {{")
    print("".join(f'  {slot} = "{color}";\n' for slot, color in base16.items()), end="")
    print("};\ncolors = {")
    print("".join(f'  {key} = "#{color.lower()}";\n' for key, color in {**nvim, **nvim_overrides}.items()), end="")
    print("};")
    print("".join(f"# {key}: {color}\n" for key, color in extra.items()))


# Self-checks: immortal's own neutrals reproduce its grays, and black negates onto the background.
assert slim(
    {slot: IMMORTAL_BASE16[slot] for slot in NEUTRALS},
    {key: IMMORTAL_BASE16[slot] for slot, key in ACCENT_BASE16.items()},
)[0] == IMMORTAL_BASE16
assert negate_color("000000", "D4D4D4") == "D4D4D4"
assert {key: turn(color, PROTON_BRAND) for key, color in PROTON_ACCENTS.items()} == PROTON_ACCENTS

show(
    "lightmetal-immortal",
    negate("D4D4D4"),
    extra={"cursor": negate_color("F274B1", "D4D4D4"), "selection": negate_color("333333", "D4D4D4")},
)
show(
    "techbase-slim",
    slim(
        dict(base00="191D23", base01="1B1F25", base02="1F242D", base03="474B65", base04="7E8193", base05="CCD5E5"),
        dict(
            alt="B85B53", string="74BAA8", type="A9B9EF",
            diag_red="F71735", diag_blue="1A8C9B", diag_yellow="FFA630", diag_green="9FDACC",
        ),
    ),
)
show(
    "techbase-lite-slim",
    slim(
        dict(base00="D4D4D4", base01="C2C2C2", base02="BDD6DF", base03="5F6078", base04="55576E", base05="202020"),
        dict(
            alt="B00000", string="45763C", type="0048C8",
            diag_red="D00000", diag_blue="0048A0", diag_yellow="F87737", diag_green="006000",
        ),
    ),
    # Immortal's selection maps onto the dark comment color here; techbase-lite's v_select instead.
    nvim_overrides={"visual": "A5C6F2"},
)
show("darkmetal-proton", swap(PROTON_ACCENTS))
show(
    "lightmetal-proton",
    negate("D4D4D4", swap(PROTON_ACCENTS)),
    extra={"cursor": negate_color(PROTON_BRAND, "D4D4D4"), "selection": negate_color("333333", "D4D4D4")},
)
for name, brand in [("darkmetal-hacker", "00674B"), ("darkmetal-race", "D40000")]:
    show(
        name,
        swap({key: turn(color, brand) for key, color in PROTON_ACCENTS.items()}),
        extra={"cursor": turn(PROTON_BRAND, brand)},
    )
