class_name Palette
extends RefCounted
## Central palette — every game color lives here. "Ultraviolet void":
## state is periwinkle, money/motion is coral-pink, the void is near-black blue.
##
## These are art constants, not balance numbers: the "all content in
## data/*.json" law covers game content and balance tuning, not colors.
## This file is the single source of truth for the palette.

const VOID := Color("090912") # background
const STATE := Color("a9b6ff") # nodes, rings, labels, stock lines (the phosphor role)
const LABEL := Color("8f9cd6") # softer state text
const DIM := Color("343a63") # routes, dim UI text
const MONEY := Color("ff4d8f") # credits, ships, anything that moves or pays
const STAR_DIM := Color("2e3354")
const STAR_BRIGHT := Color("5d6690")
const STAR_TINT := Color("d9a8c9") # rare tinted stars

const BRIGHTEN := 1.5


static func boosted(col: Color) -> Color:
	## All on-screen elements render 50% brighter; the void stays deep black.
	return Color(col.r * BRIGHTEN, col.g * BRIGHTEN, col.b * BRIGHTEN)
