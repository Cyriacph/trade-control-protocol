class_name Palette
extends RefCounted
## Central palette — every game color lives here. "Ultraviolet void":
## state is periwinkle, money/motion is coral-pink, the void is near-black blue.
##
## These are art constants, not balance numbers: the "all content in
## data/*.json" law covers game content and balance tuning, not colors.
## This file is the single source of truth for the palette.
## No draw-time color transforms: channel clamping turns periwinkle into white.

const VOID := Color("090912") # background
const STATE := Color("a9b6ff") # nodes, rings, labels, stock lines (the phosphor role)
const LABEL := Color("8f9cd6") # softer state text
const DIM := Color("343a63") # routes, dim UI text
const MONEY := Color("ff4d8f") # credits, ships, anything that moves or pays
const STAR_DIM := Color("2e3354")
const STAR_BRIGHT := Color("5d6690")
