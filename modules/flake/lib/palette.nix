let
  /**
    every colour as `#rrggbb`, by name. also merged into the palette itself,
    so `palette.text` and `palette.colors.text` are the same

    hermit, after isabelroses.com: bone on near black, hairline rules, no
    hue. the accent is the text colour, and red is kept for alerts

    # Example

    ```nix
    palette.colors.border
    => "#2c2a27"
    ```
  */
  colors = {
    base = "#0a0a0a";
    surface = "#111110";
    surfaceRaised = "#161514";
    overlay = "#1c1b19";
    border = "#2c2a27";
    borderStrong = "#3d3a36";
    text = "#e9e4da";
    textMuted = "#8a857c";
    textSubtle = "#5c5852";
    textOnAccent = "#0a0a0a";

    # no colour accent, ink is the accent
    accent = "#e9e4da";
    alert = "#ff6b6b";

    # hues only for the console and terminal ansi slots, never for ui
    red = "#ff6b6b";
    green = "#a6e3a1";
    yellow = "#f9e2af";
    blue = "#89b4fa";
    pink = "#f5c2e7";
    teal = "#94e2d5";
  };

  /**
    the same names for light surfaces: ink on white

    # Example

    ```nix
    palette.light.text
    => "#000000"
    ```
  */
  light = {
    base = "#ffffff";
    surface = "#f7f7f7";
    surfaceRaised = "#efefef";
    overlay = "#e6e6e6";
    border = "#d6d6d6";
    borderStrong = "#b8b8b8";
    text = "#000000";
    textMuted = "#666666";
    textSubtle = "#8f8f8f";
    textOnAccent = "#ffffff";

    accent = "#000000";
    alert = "#b42318";
  };

  hexByte = hex: (builtins.fromTOML "v = 0x${hex}").v;
  toRgb =
    hex:
    toString (hexByte (builtins.substring 1 2 hex))
    + " "
    + toString (hexByte (builtins.substring 3 2 hex))
    + " "
    + toString (hexByte (builtins.substring 5 2 hex));

  /**
    every colour as space separated channels, for css that wraps them in
    `rgb()`

    # Example

    ```nix
    palette.rgb.text
    => "233 228 218"
    ```
  */
  rgb = builtins.mapAttrs (_: toRgb) colors;

  round = x: builtins.floor (x + 0.5);
  abs = x: if x < 0 then -x else x;
  max3 =
    a: b: c:
    if a > b then (if a > c then a else c) else (if b > c then b else c);
  min3 =
    a: b: c:
    if a < b then (if a < c then a else c) else (if b < c then b else c);
  # float modulo, for the hue wheel
  fmod = x: m: x - m * builtins.floor (x / m);
  toHsl =
    hex:
    let
      ch = i: hexByte (builtins.substring i 2 hex) / 255.0;
      r = ch 1;
      g = ch 3;
      b = ch 5;
      hi = max3 r g b;
      lo = min3 r g b;
      d = hi - lo;
      l = (hi + lo) / 2;
      s = if d == 0 then 0 else d / (1 - abs (2 * l - 1));
      h =
        if d == 0 then
          0
        else if hi == r then
          60 * fmod ((g - b) / d) 6
        else if hi == g then
          60 * ((b - r) / d + 2)
        else
          60 * ((r - g) / d + 4);
    in
    "${toString (round h)} ${toString (round (s * 100))}% ${toString (round (l * 100))}%";

  /**
    every colour as `h s% l%`, for css that wraps it in `hsl()`

    # Example

    ```nix
    palette.hsl.text
    => "40 25% 88%"
    ```
  */
  hsl = builtins.mapAttrs (_: toHsl) colors;
in
colors
// {
  inherit
    colors
    light
    rgb
    hsl
    ;
}
