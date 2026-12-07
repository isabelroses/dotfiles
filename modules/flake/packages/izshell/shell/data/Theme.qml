pragma Singleton

import QtQuick
import Quickshell

Singleton {
  id: root

  property Colors colors: Colors {}
  property Fonts fonts: Fonts {}

  component Colors: QtObject {
    readonly property bool light: Settings.appearance.theme === "light"
    readonly property var p: light ? latte : dark

    // hermit, after isabelroses.com: bone on near black, hairlines, no hue.
    // the accent is the text colour; red is kept for errors. the other hues
    // are only for screenshot annotation pens, never for chrome
    readonly property var dark: ({
      base: "#0a0a0a", surface: "#111110", surfaceRaised: "#161514", overlay: "#1c1b19",
      border: "#2c2a27", borderStrong: "#3d3a36",
      text: "#e9e4da", textMuted: "#8a857c", textSubtle: "#5c5852", textOnAccent: "#0a0a0a",
      alert: "#ff6b6b",
      yellow: "#f9e2af", green: "#a6e3a1", blue: "#89b4fa", mauve: "#cba6f7",
      scrim: "#b0000000",
    })

    // ink on white; raised surfaces step darker, mirroring how dark steps lighter
    readonly property var latte: ({
      base: "#ffffff", surface: "#f7f7f7", surfaceRaised: "#efefef", overlay: "#e6e6e6",
      border: "#d6d6d6", borderStrong: "#b8b8b8",
      text: "#000000", textMuted: "#666666", textSubtle: "#8f8f8f", textOnAccent: "#ffffff",
      alert: "#b42318",
      yellow: "#df8e1d", green: "#40a02b", blue: "#1e66f5", mauve: "#8839ef",
      scrim: "#80000000",
    })

    property color base: p.base
    property color surface: p.surface
    property color surfaceRaised: p.surfaceRaised
    property color overlay: p.overlay

    property color border: p.border
    property color borderStrong: p.borderStrong

    property color text: p.text
    property color textMuted: p.textMuted
    property color textSubtle: p.textSubtle

    // annotation pens only
    property color red: p.alert
    property color yellow: p.yellow
    property color green: p.green
    property color blue: p.blue
    property color mauve: p.mauve

    property color accent: text
    property color textOnAccent: p.textOnAccent
    property color accentSoft: Utils.withAlpha(accent, 0.08)

    property color error: p.alert
    property color success: text

    property color scrim: p.scrim
  }

  component Fonts: QtObject {
    // mono for everything; serif italics for titles and the clock
    property string sans: "IBM Plex Mono"
    property string mono: "IBM Plex Mono"
    property string serif: "Bodoni Moda"
  }

  readonly property int _r: Settings.appearance.rounding
  property int rounding: Math.round(_r * 1.5)
  property int radiusMd: _r
  property int radiusSm: _r
  property int radiusXs: Math.ceil(_r / 2)
  property int radiusRound: _r

  readonly property int cardThickness: 44
  readonly property int cardGap: 4
  // cards are a step rounder than the controls inside them
  readonly property int cardRadius: _r > 0 ? Math.round(_r * 1.4) : 0
  // controls sitting inside a bar card, concentric with its corners
  readonly property int innerRadius: Math.max(0, cardRadius - 5)
  // floating popups (sheet, calendar, toasts, launcher) are a step rounder again
  readonly property int sheetRadius: cardRadius > 0 ? cardRadius + 4 : 0

  // radius for a thin bar, dot or pill: fully round ends, capped by the rounding setting
  function pill(size: real): real {
    return Math.min(size / 2, _r);
  }

  readonly property real _speed: Settings.appearance.animations ? Settings.appearance.animation_speed : 0
  property int animFast: 120 * _speed
  property int animNormal: 280 * _speed
  // emphasised ease: quick start, long soft landing
  readonly property list<real> curve: [0.2, 0, 0, 1, 1, 1]
}
