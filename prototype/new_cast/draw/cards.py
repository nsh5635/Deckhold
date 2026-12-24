import sys,json; from mk import draw
S=" One single large subject filling the center of the square, bold simple silhouette that reads at a tiny size, strong glow and contrast. Very dark plain background with a soft vignette. Fantasy strategy card game artwork, painterly illustration, crisp detail, rich believable materials. No people, no hands, no text, no letters, no border, no frame."
C=dict(
firestorm="A huge flaming meteor crashing diagonally down, trailing roaring orange fire and sparks",
ward="A round steel tower shield with three broken arrows shattering against it, pale golden light, front view",
nullify="A clear blue crystal orb held inside a glowing cyan magic dome barrier, violet magic sparks bouncing off",
steady="A massive heavy iron-banded kite shield planted firmly in cracked stone ground, warm golden rim light, front view",
banner="A tall royal blue war banner with gold trim waving on a golden pole, glowing golden light, no symbols on the cloth",
breath="A small bright white soul flame burning inside a glass lantern of silver, last candle light, soft warm glow",
longshot="A single golden hawk eye with a sharp black pupil, glowing amber, feathers around it, extreme close-up",
vines="A single arrow wrapped in glowing green thorny vines with leaves, pointing diagonally up",
renew="A glowing green seedling with two leaves sprouting from dark soil, surrounded by floating emerald light motes",
boots="A pair of light green leather elven boots with small white feathered wings at the ankles, swirling wind trails",
cloak="An empty hooded cloak of dark violet shadow floating by itself, pitch black empty hood, smoke at the hem, purple rim light",
rage="A roaring red war mask with horns and tusks, wrapped in blazing crimson energy, front view",
flame="A broad axe blade engulfed in bright orange flames, vertical, front view",
bomb="A wooden gunpowder barrel with iron hoops and a lit sparking fuse on top, glowing hot orange sparks",
double="Two identical crossed goblin daggers with green glowing blades, one solid and one its ghostly translucent mirror copy",
loot="An open leather sack overflowing with shiny gold coins and a red ruby",
leech="A curved black dagger dripping with glowing crimson red energy, a large blood red gem in the hilt, vertical",
thorns="A dark iron breastplate covered with long sharp steel spikes, purple rim light, front view, empty armor",
undying="A cracked human skull with bright green ghost fire rising from its eye sockets, front view",
moon="A huge bright full moon with silver blue light, a black wolf silhouette howling in front of it",
plague="A bubbling glass flask of toxic green slime with sickly green fumes shaped like a cloud, dripping")
if __name__=='__main__':
    ks=list(C)[int(sys.argv[1]):int(sys.argv[2])]; print(json.dumps(draw([('dh_cards/'+k,C[k]+'.'+S) for k in ks],(512,512),int(sys.argv[3])),separators=(',',':')))
