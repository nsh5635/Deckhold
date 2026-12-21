extends RefCounted
## The only place the view hardcodes colours (placeholder art).
## Palette files under game/data/palette are deliberately not loaded here yet.

const TEAM := [Color("2f6bff"), Color("ff4433")] # team 0 = bottom/blue, 1 = top/red
const TEAM_DARK := [Color("1d3f99"), Color("a82418")]
const NEUTRAL := Color("8c8c94")
const OUTLINE := Color("1a1420")

# Terrain
const GRASS_A := Color("5a8c3c")
const GRASS_B := Color("54853a")
const WATER_A := Color("3a6eb4")
const WATER_B := Color("3568ac")
const WATER_EDGE := Color("2c4f80")
const WATER_SHINE := Color("7fb0e6")
const STONE_A := Color("a39e94")
const STONE_B := Color("928d83")
const STONE_RAIL := Color("6b665e")
const DEPLOY_HINT := Color("e8e4b0")

# Characters / props
const SKIN := Color("f0c090")
const STEEL := Color("a9b2c3")
const STEEL_DARK := Color("6f7890")
const BLADE := Color("e8eef4")
const BLADE_DARK := Color("aab4c0")
const GOLD := Color("e6b43c")
const LEATHER := Color("6b4428")
const WOOD := Color("8a5a30")
const PANTS := Color("4a3a2a")
const BOOT := Color("2c2018")
const GOBLIN := Color("6aa040")
const GOBLIN_DARK := Color("4c7a30")
const EYE := Color("ffd84a")
const WHITE := Color("f5f5eb")
const DARK := Color("2a2430")
const DUST := Color("c8a878")
const TOWER_STONE := Color("8d8a96")
const TOWER_STONE_LIGHT := Color("a8a5b0")
const TOWER_STONE_DARK := Color("6e6b78")
const SHADOW := Color(0.08, 0.06, 0.1, 0.45)

# Hit spark (hard-edged, brightest first)
const SPARK := [Color("fff1b0"), Color("e6b43c"), Color("ff8a1e"), Color("ff4433")]

# HUD
const HUD_BG := Color("1e1a26")
const HUD_LINE := Color("3a3448")
const HUD_TEXT := Color("f5f5eb")
const HUD_DIM := Color("9a94a8")
const MANA := Color("b84cff")
const MANA_DARK := Color("4a2a66")
const HP_EMPTY := Color("3a2a2a")
