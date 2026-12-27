class_name Palette
extends RefCounted
## Central palette — military-amber phosphor per the reference board.
## Flat, dark, sharp, dense. Every game color lives here. These are art
## constants, not balance numbers; this file is the single source of
## truth. No draw-time color transforms, ever: these values are the only
## place brightness lives.
##
## Roles: STATE primary amber; STATE_DIM routes, gridlines, disabled text,
## dim borders; LABEL secondary text; BRIGHT money/motion (credits, ships,
## core dots, selection); ALERT reserved for failures and jams — use
## sparingly; LED_GREEN hardware status LEDs only.

const VOID := Color("0a0a0a")  # background
const PANEL := Color("141414")  # panel bodies
const FIELD := Color("1a1a1a")  # inset fields, table rows
const STATE := Color("ffb300")  # borders, rings, labels, primary text
const STATE_DIM := Color("5c4300")  # routes, gridlines, disabled, dim borders
const LABEL := Color("c08a2e")  # secondary text
const BRIGHT := Color("ffdd57")  # money/motion: credits, ships, core dots, selection
const ALERT := Color("ff4040")  # reserved: failures, jams — use sparingly
const NEUTRAL := Color("8f8f8f")  # greybox exception only: hollow slot glyph + progress bar
const LED_GREEN := Color("4de05a")  # hardware status LEDs only
const STAR_DIM := Color("3a3222")
const STAR_BRIGHT := Color("5a4a28")
