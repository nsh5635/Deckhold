"""What each figure holds and which clips it wears."""
D=(0,-1,0)
# weapon, length (body height 1), grip (from its foot), hand; carry: where it points when it only hangs
ARM=dict(swordsman=dict(w='sword',n=.56,g=.20),healer=dict(w='sunstaff',n=.98,g=.50,aim=(0,-.3,5)),wall_archer=dict(w='bow',n=.74,g=.49,hand='L',noflip=1,off=.045),pikeman=dict(w='pike',n=1.35,g=.36,aim=(0,-.3,5)),
 hook=dict(w='hook',n=.34,g=.50),goblin_knifer=dict(w='dagger',n=.44,g=.27),goblin_warrior=dict(w='axe',n=.66,g=.26),shaman=dict(w='emberstaff',n=.98,g=.48,aim=(0,-.3,5)),bomber=dict(w='bomb',n=.24,g=.42,off=.05),
 bones=dict(w='bonebow',n=.78,g=.49,hand='L',noflip=1,off=.045),warden=dict(w='rustshield',n=.50,shield=1),elf_blade=dict(w='sabre',n=.55,g=.2,two=1),scout=dict(w='dagger',n=.36,g=.27,two=1),druid=dict(w='vinestaff',n=.98,g=.46,aim=(0,-.3,5)),rider=dict(w='lance',n=1.3,g=.40,aim=(0,-.3,5)))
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
# which attacks answer a card's single blows, its several blows, and which strike the ground
BLOWS=dict(swordsman=dict(one=['atk1','atk2'],many=['atk3']),healer=dict(one=['atk1','atk1','atk2']),druid=dict(one=['atk1','atk1','atk2']),wall_archer=dict(one=['atk1'],many=['atk2']),goblin_warrior=dict(one=['atk1','atk2'],many=['atk3'],ground=['atk2']),elf_tree=dict(ground=['atk2']))
XT=dict(cast=['Spell_Simple_Enter','Spell_Simple_Shoot','Spell_Simple_Exit'],shoot=['Bow_Aim_Neutral','Bow_Shoot'],thrust=['Punch_Cross'],lift=['Idle_Torch_Loop'],rapid=['Bow_Aim_Neutral','Bow_RapidShoot_Loop','Bow_Shoot'])
def clips(who):
    i,w,r,a=ACT[who]; s={i,w,r[0],'Hit_Chest','Death01'}
    for q in a: s|=set(XT[q]) if isinstance(q,str) else set(q[0].split('+'))
    return s
