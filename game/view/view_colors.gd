extends RefCounted
## The only place the view names colours. Every value is a master68 palette
## entry (game/data/palette/master68.hex); view_smoke.gd verifies that.
## Index numbers in the comments are master68 indices.

const TEAM := [Color("2f6bff"), Color("ff4433")] # 59, 61: team 0 = bottom/blue, 1 = top/red
const TEAM_DARK := [Color("2a2fc0"), Color("b4144a")] # 60, 62
const TEAM_LIGHT := Color("fff1b0") # 63
const NEUTRAL := Color("787882") # 52
const OUTLINE := Color("18102e") # 32

# Terrain (tile rule: indices 0-58 only)
const GRASS_A := Color("568e2f") # 11
const GRASS_B := Color("499626") # 8
const GRASS_TUFT := Color("368428") # 13
const WATER_A := Color("2b73bc") # 14
const WATER_B := Color("2b73bc") # 14
const WATER_EDGE := Color("184c95") # 25
const WATER_SHINE := Color("3491cf") # 12
const STONE_A := Color("b19979") # 6
const STONE_B := Color("927a7f") # 10
const STONE_RAIL := Color("5e626b") # 18
const DEPLOY_HINT := Color("e2d6ab") # 0

# Characters / props
const SKIN := Color("e8b482") # 41
const STEEL := Color("c8c8be") # 43
const STEEL_DARK := Color("787882") # 52
const BLADE := Color("f5f5eb") # 42
const BLADE_DARK := Color("c8c8be") # 43
const GOLD := Color("e6b43c") # 48
const GOLD_DARK := Color("aa7828") # 49
const LEATHER := Color("7c4933") # 19
const WOOD := Color("965c38") # 17
const PANTS := Color("4c2728") # 28
const BOOT := Color("1e1c24") # 51
const GOBLIN := Color("a0b94b") # 53
const GOBLIN_DARK := Color("789637") # 54
const EYE := Color("e6e678") # 58
const WHITE := Color("f5f5eb") # 42
const DARK := Color("1e1c24") # 51
const DUST := Color("b19979") # 6
const TOWER_STONE := Color("787882") # 52
const TOWER_STONE_LIGHT := Color("c8c8be") # 43
const TOWER_STONE_DARK := Color("5e626b") # 18
const TOWER_STONE_DEEP := Color("3c3c46") # 50
const ROOF_DARK := Color("504c51") # 20
const SHADOW := Color("18102e") # 32, drawn as a checkerboard, never translucent

# Hit spark (fx16, hard-edged, brightest first)
const SPARK := [Color("fff1b0"), Color("e6b43c"), Color("ff8a1e"), Color("ff4433")]

# HUD
const HUD_BG := Color("1e1c24") # 51
const HUD_LINE := Color("3c3141") # 29
const HUD_TEXT := Color("f5f5eb") # 42
const HUD_DIM := Color("c8c8be") # 43
const HUD_DIMMER := Color("787882") # 52
const MANA := Color("9646a0") # 44
const MANA_DARK := Color("6e3278") # 45
const MANA_EMPTY := Color("3c3141") # 29
const HP_EMPTY := Color("4c2728") # 28

# Cards
const CARD_BG := Color("1e264f") # 31
const CARD_BG_DIM := Color("000015") # 38
const CARD_EDGE := Color("787882") # 52
const CARD_EDGE_DIM := Color("3c3c46") # 50
const CARD_SELECT := Color("e6b43c") # 48
const CARD_TEXT_DIM := Color("787882") # 52

# Result banner
const BANNER_WIN := Color("184c95") # 25
const BANNER_LOSE := Color("852638") # 27
const BANNER_DRAW := Color("504c51") # 20


## All named colours above (for the palette test).
static func all_colors() -> Array[Color]:
	var out: Array[Color] = []
	for k in (load("res://game/view/view_colors.gd") as GDScript).get_script_constant_map().values():
		if k is Color:
			out.append(k)
		elif k is Array:
			for c in k:
				if c is Color:
					out.append(c)
	return out
