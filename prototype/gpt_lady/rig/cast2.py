"""What each figure holds and which clips it wears."""
D=(0,-1,0)
# weapon, length (body height 1), grip (from its foot), hand; carry: where it points when it only hangs
ARM=dict(swordsman=dict(w='sword',n=.56,g=.20),healer=dict(w='sunstaff',n=.98,g=.50,aim=(0,-.3,5)),wall_archer=dict(w='bow',n=.74,g=.49,hand='L',noflip=1,off=.045),pikeman=dict(w='pike',n=1.35,g=.36,aim=(0,-.3,5)),
 hook=dict(w='hook',n=.34,g=.50),goblin_knifer=dict(w='dagger',n=.44,g=.27),goblin_warrior=dict(w='axe',n=.66,g=.26),shaman=dict(w='emberstaff',n=.98,g=.48,aim=(0,-.3,5)),bomber=dict(w='bomb',n=.24,g=.42,off=.05),
 bones=dict(w='bonebow',n=.78,g=.49,hand='L',noflip=1,off=.045),warden=dict(w='rustshield',n=.50,shield=1),elf_blade=dict(w='sabre',n=.55,g=.2,two=1),scout=dict(w='dagger',n=.36,g=.27,two=1),druid=dict(w='vinestaff',n=.98,g=.46,aim=(0,-.3,5)),rider=dict(w='lance',n=1.3,g=.40,aim=(0,-.3,5)))
ARM|=dict(paladin=dict(w='hammer',n=.82,g=.30,aim=(0,-1.4,5)),cannoneer=dict(w='cannon',n=.60,g=.16,aim=(0,-2.4,1)))
ARM|=dict(duelist=dict(w='rapier',n=.60,g=.085),moon_priestess=dict(w='bowl',n=.17,g=.2,aim=(0,-.2,6)),thorn_lancer=dict(w='spear',n=1.22,g=.40,aim=(0,-.3,5)),guardian_angel=dict(w='longsword',n=.66,g=.13),
 drummer=dict(w='club',n=.40,g=.24,two=1),necromancer=dict(w='skullstaff',n=1.0,g=.46,aim=(0,-.3,5)),headless=dict(w='longsword',n=.80,g=.13),gravekeeper=dict(w='shovel',n=.92,g=.34,aim=(0,-.5,5)))
# idle, walk, ready, the attacks: (clip, from, to, armed)
I,F,W,J='Idle_Loop','Idle_No_Loop','Walk_Formal_Loop','Jog_Fwd_Loop'
R=lambda *n,**k:('+'.join('Sword_'+q for q in n),)
ACT=dict(swordsman=(I,W,('Sword_Block',0,1.2),[R('Regular_A','Regular_A_Rec'),R('Regular_B','Regular_B_Rec'),R('Regular_A','Regular_B','Regular_B_Rec')]),
 healer=(I,W,('Yes',0,1.6,0),['cast','lift']),wall_archer=(I,W,('Bow_Notch',.6,2.1),['shoot','rapid']),pikeman=(I,W,('Idle_Shield_Loop',0,1.4),['thrust',R('Heavy_B','Heavy_B_Rec')]),
 hook=(F,W,('Idle_FoldArms_Loop',0,1.6,0),[('Melee_Hook+Melee_Hook_Rec',),('OverhandThrow',0,1.3)]),goblin_knifer=(I,'Walk_Loop',('Surprise',.2,1.6),[R('Light_A','Light_A_Rec'),R('Light_B','Light_B_Rec')]),
 goblin_warrior=(F,'Walk_Fwd_Loop',('MonsterTransformation',0,2.1),[R('Heavy_B','Heavy_B_Rec'),('Sword_GroundPound',0,1.2),R('Heavy_A','Heavy_A_Rec')]),spiker=(F,'Walk_Fwd_Loop',('MonsterTransformation',0,2.1),[('Shield_Dash',0,1.1),('Melee_Uppercut',0,1.1)]),
 shaman=(I,W,('Dance_Loop',0,2),['cast','lift']),bomber=(I,'Walk_Loop',('Surprise',.2,1.6),[('OverhandThrow',0,1.3)]),bones=(I,W,('Bow_Notch',.6,2.1),['shoot']),
 warden=(F,'Walk_Fwd_Loop',('Idle_Shield_Loop',0,1.6),[('Shield_OneShot',0,.8),('Shield_Dash',0,1.1)]),zombie=('Zombie_Idle_Loop','Zombie_Walk_Fwd_Loop',('Zombie_Scratch',0,1.0),[('Zombie_Scratch',0,1.8),('Zombie_Bite',0,1.5)]),
 werewolf=(F,'Walk_Fwd_Loop',('MonsterTransformation',0,2.1),[('Zombie_Scratch',0,1.8),('Melee_Hook+Melee_Hook_Rec',)]),elf_blade=(I,W,('Sword_Light_D',0,1.6),[R('Light_A','Light_B','Light_B_Rec'),R('Regular_A','Regular_B','Regular_B_Rec')]),
 elf_tree=(F,'Walk_Fwd_Loop',('MonsterTransformation',0,2.1),[('Melee_Hook+Melee_Hook_Rec',),('Sword_GroundPound',0,1.2)]),druid=(I,W,('Yes',0,1.6,0),['cast',('Farm_PlantSeed',.2,2.4,0)]),
 scout=(I,'Walk_Loop',('JogToFlip',0,1.2),[R('Light_A','Light_A_Rec'),R('Light_C','Light_C_Rec')]),rider=('Driving_Loop','Driving_Loop',('Driving_Loop',0,1.6),['thrust']))
ACT|=dict(paladin=(I,W,('Yes',0,1.6,0),[R('Heavy_B','Heavy_B_Rec'),R('Regular_B','Regular_B_Rec'),('Sword_GroundPound',0,1.2)]),cannoneer=(I,W,('Pistol_Reload',0,None,0),['fire']))
ARM|=dict(wisp=dict(w='lantern',n=.34,g=.03,aim=(0,0,-9)),reaper=dict(w='scythe',n=1.05,g=.42,aim=(0,-.3,5)),wind_elemental=dict(w='mace',n=.62,g=.20))
ARM|=dict(boar_rider=dict(w='waraxe',n=.46,g=.2))
AI='Sword_Aerial_Idle_Loop'
ACT|=dict(duelist=(I,W,('Sword_Block',0,1.2),[R('Light_A','Light_A_Rec'),R('Light_C','Light_C_Rec'),R('Light_A','Light_B','Light_B_Rec')]),moon_priestess=(I,W,('Yes',0,1.6,0),['lift','cast']),thorn_lancer=(I,W,('Idle_Shield_Loop',0,1.4),['thrust',R('Heavy_B','Heavy_B_Rec')]),
 guardian_angel=(I,I,('Yes',0,1.6,0),[R('Aerial_A','Aerial_A_Rec'),R('Regular_B','Regular_B_Rec')]),gargoyle=(F,F,('MonsterTransformation',0,2.1),[('Zombie_Scratch',0,1.8),('Melee_Hook+Melee_Hook_Rec',)]),
 drummer=(F,'Walk_Fwd_Loop',('Dance_Loop',0,2),['lift',R('Light_A','Light_B','Light_B_Rec')]),necromancer=(I,W,('Idle_Torch_Loop',0,1.6,0),['cast','lift']),headless=(F,'Walk_Fwd_Loop',('Sword_Block',0,1.2),[R('Heavy_B','Heavy_B_Rec'),R('Regular_B','Regular_B_Rec'),R('Heavy_A','Heavy_A_Rec')]),gravekeeper=(I,W,('Yes',0,1.6,0),[R('Heavy_B','Heavy_B_Rec'),('Sword_GroundPound',0,1.2)]))
ACT|=dict(moss_bear=(F,'Walk_Fwd_Loop',('MonsterTransformation',0,2.1),[('Zombie_Scratch',0,1.8),('Melee_Hook+Melee_Hook_Rec',),('Sword_GroundPound',0,1.2)]))
ACT|=dict(wisp=(I,I,('Idle_Torch_Loop',0,1.6,0),['cast','lift']),reaper=(I,I,('Yes',0,1.6,0),[R('Heavy_B','Heavy_B_Rec'),R('Heavy_A','Heavy_A_Rec')]),wind_elemental=(F,F,('MonsterTransformation',0,2.1),[R('Regular_B','Regular_B_Rec'),R('Heavy_B','Heavy_B_Rec')]))
HOVER=dict(wisp=(.10,16),reaper=(.10,22),wind_elemental=(.12,22),guardian_angel=(.12,22),gargoyle=(.12,24)) # how far off the ground it hangs, how it leans when it flies on
# which attacks answer a card's single blows, its several blows, and which strike the ground
BLOWS=dict(swordsman=dict(one=['atk1','atk2'],many=['atk3']),healer=dict(one=['atk1','atk1','atk2']),druid=dict(one=['atk1','atk1','atk2']),wall_archer=dict(one=['atk1'],many=['atk2']),goblin_warrior=dict(one=['atk1','atk2'],many=['atk3'],ground=['atk2']),elf_tree=dict(ground=['atk2']))
XT=dict(cast=['Spell_Simple_Enter','Spell_Simple_Shoot','Spell_Simple_Exit'],shoot=['Bow_Aim_Neutral','Bow_Shoot'],thrust=['Punch_Cross'],lift=['Idle_Torch_Loop'],fire=['Pistol_Aim_Neutral','Pistol_Shoot'],rapid=['Bow_Aim_Neutral','Bow_RapidShoot_Loop','Bow_Shoot'])
BLOWS|=dict(paladin=dict(one=['atk1','atk2','atk3'],many=['atk3'],ground=['atk3']))
BLOWS|=dict(moss_bear=dict(ground=['atk3']),gravekeeper=dict(ground=['atk2']))
def clips(who):
    i,w,r,a=ACT[who]; s={i,w,r[0],'Hit_Chest','Death01'}
    for q in a: s|=set(XT[q]) if isinstance(q,str) else set(q[0].split('+'))
    return s
