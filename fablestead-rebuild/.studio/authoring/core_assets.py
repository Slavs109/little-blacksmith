import os
from pathlib import Path
# Same exact original shared helper/camera/material pipeline as golden V2.
lib=Path(__file__).with_name('shared_golden_assets.py').read_text()
exec(lib.split('for key,fn,sc,z in [')[0])
def roof(m,half,depth,ridge,eave,colors):
 theta=math.atan2(ridge-eave,half);length=math.hypot(half,ridge-eave)
 for s in [-1,1]:
  rot=(0,s*theta,0)
  box('Timber roof core',(s*half/2,0,(ridge+eave)/2),(length+.12,depth+.12,.17),m['dark wood'],.08,rot)
  for row in range(5):
   t=(row+.43)/5;x=s*half*t;z=ridge-(ridge-eave)*t+.11
   count=round(depth/.28)
   for j in range(count):
    y=-depth*.5+.14+j*.28+(0.035 if row%2 else 0)
    box('Shaped overlapping roof tile',(x,y,z+random.uniform(-.012,.012)),(length/5+.085,.28,.105),m[random.choice(colors)],.040,rot)
  beam('Warm roof edge',(s*half,-depth*.53,eave),(s*half,depth*.53,eave),.14,m['warm wood'])
 for j in range(round(depth/.29)):
  ell('Ridge cap',(0,-depth*.5+.14+j*.29,ridge+.13),(.15,.17,.11),m[colors[-1]])
def bakery(m):
 # Compact masonry bakery with asymmetrical side brick oven and a covered bread counter.
 box('Stone bakery plinth',(-.27,0,.29),(2.38,2.08,.30),m['stone dark'],.07)
 for y in [-1.02,1.02]:
  for j in range(8):box('Foundation dressed stone',(-1.31+j*.297,y,.35),(.27,.19,.23),m[random.choice(['stone','stone light'])],.035)
 prism('Ochre bakery gable',[(-1.36,.43),(.90,.43),(.90,1.62),(-.23,2.34),(-1.36,1.62)],-.96,.96,m['gold plaster'],.055)
 for x in [-1.35,.90]:
  for y in [-.98,.98]:beam('Oak bakery corner',(x,y,.45),(x,y,1.66),.16,m['wood'])
 for y in [-1.01,1.01]:
  beam('Cross wall timber',(-1.36,y,1.63),(.90,y,1.63),.13,m['warm wood'])
  beam('Left gable brace',(-1.36,y,1.63),(-.23,y,2.30),.12,m['wood'])
  beam('Right gable brace',(.90,y,1.63),(-.23,y,2.30),.12,m['wood'])
 # Roof same profile, blue-grey tiles; translate only these new roof parts.
 before=set(bpy.data.objects)
 roof(m,1.40,2.40,2.50,1.65,['blue1','blue2','blue3'])
 for o in set(bpy.data.objects)-before:o.location.x-=.23
 # arched door on left, open bread-serving hatch on right.
 arch=[(-1.16,.43),(-.56,.43),(-.56,1.04)]+[(-.86+.30*math.cos(t),1.04+.28*math.sin(t)) for t in [i*math.pi/10 for i in range(1,11)]]
 prism('Arched dark oak entry frame',arch,-1.13,-.98,m['wood'],.045)
 prism('Honey oak plank door',[(x*.93-.06,z*.94+.03) for x,z in arch],-1.18,-1.12,m['warm wood'],.02)
 for x in [-1.03,-.86,-.69]:beam('Door plank line',(x,-1.19,.48),(x,-1.19,1.17),.024,m['wood'])
 ell('Brass latch',(-.67,-1.23,.86),(.045,.035,.045),m['brass'])
 box('Threshold',(-.86,-1.19,.23),(.77,.38,.15),m['stone light'],.055)
 box('Inset counter dark interior',(.29,-1.01,1.13),(.86,.17,.68),m['dark wood'],.065)
 for x in [-.19,.76]:beam('Serving hatch posts',(x,-1.18,.78),(x,-1.18,1.50),.11,m['warm wood'])
 box('Wide bread shelf',(.29,-1.27,.78),(1.08,.47,.13),m['warm wood'],.038)
 for j in range(4):
  x=-.02+j*.19
  ell('Baked golden loaf',(x,-1.36,.91),(.095,.14,.095),m['cloth'])
  for dx in [-.025,.035]:beam('Bread scoring',(x+dx,-1.45,.96),(x+dx+.035,-1.32,.98),.017,m['warm wood'])
 # Awnings made of overlapping warm fabric panels.
 for j in range(5):
  x=-.16+j*.19
  box('Striped bakery awning',(x,-1.29,1.57),(.205,.53,.075),m['cloth red' if j%2==0 else 'cloth light'],.035,(.19,0,0))
 beam('Awning front oak rail',(-.25,-1.58,1.53),(.82,-1.58,1.53),.07,m['wood'])
 # Bread icon is original sculpted wheat and oval loaf, no logo/text.
 box('Shop sign oak mounting',(-.86,-1.10,1.59),(.63,.16,.29),m['wood'],.05)
 ell('Carved bread emblem',(-.86,-1.20,1.58),(.24,.06,.105),m['cloth'])
 for x in [-.95,-.85,-.75]:beam('Carved diagonal slash',(x,-1.25,1.53),(x+.08,-1.25,1.64),.025,m['warm wood'])
 # Visible roundish side oven built by stacked masonry and arched opening.
 box('Brick oven masonry base',(1.12,.42,.34),(1.04,1.35,.35),m['stone'],.10)
 ell('Rounded brick bake oven',(1.12,.42,.81),(.57,.60,.66),m['red1'])
 for j in range(3):
  z=.48+j*.21;r=.53*math.sqrt(max(.2,1-((z-.78)/.70)**2))
  for k in range(9):
   a=-math.pi*.5+k*math.pi/8
   o=box('Oven individual fired brick',(1.12+r*math.cos(a),.42+r*math.sin(a),z),(.22,.14,.15),m[random.choice(['red1','red2','red3','red4'])],.04,(0,0,a+math.pi/2))
 box('Oven iron arch inset',(1.62,.42,.75),(.10,.60,.54),m['dark wood'],.18)
 box('Oven ledge',(1.62,.42,.48),(.32,.76,.13),m['stone light'],.05)
 box('Tall compact brick chimney',(1.12,.62,1.62),(.37,.37,.95),m['red1'],.045)
 for z in [1.39,1.53,1.67,1.81,1.95]:
  box('Chimney mortar course',(1.12,.62,z),(.40,.40,.04),m['stone dark'],.013)
 box('Chimney cap',(1.12,.62,2.14),(.50,.50,.15),m['stone'],.05)
 box('Dark flue',(1.12,.62,2.23),(.27,.27,.025),m['dark wood'],.03)
 # Small firewood stack under oven shelf.
 for i in range(3):
  for j in range(2):
   o=ell('Split firewood log',(1.0+i*.16,-.61,.23+j*.13),(.11,.24,.085),m['warm wood'])
   ell('Pale exposed log end',(1.0+i*.16,-.84,.23+j*.13),(.075,.035,.064),m['cloth'])
def guard(m):
 # Low, practical timber lookout with four stout legs on masonry pads.
 for x in [-.76,.76]:
  for y in [-.66,.66]:
   box('Chamfered stone footing',(x,y,.24),(.38,.38,.23),m['stone'],.08)
   beam('Heavy oak support',(x,y,.32),(x,y,1.41),.19,m['wood'])
   beam('Lookout upper post',(x,y,1.37),(x,y,2.14),.14,m['warm wood'])
 # diagonal bracing, actual open platform.
 for y in [-.67,.67]:
  beam('Cross brace',(-.76,y,.45),(.76,y,1.24),.11,m['warm wood'])
  beam('Cross brace',(.76,y,.45),(-.76,y,1.24),.11,m['warm wood'])
 for x in [-.76,.76]:
  beam('Side brace',(x,-.66,.42),(x,.66,1.24),.12,m['warm wood'])
  beam('Side brace',(x,.66,.42),(x,-.66,1.24),.12,m['warm wood'])
 box('Thick lookout platform',(0,0,1.40),(1.87,1.66,.19),m['wood'],.06)
 for j in range(7):box('Deck oak board',(-.78+j*.26,0,1.52),(.245,1.57,.085),m['warm wood'],.025)
 for y in [-.72,.72]:
  # Split front rail at the ladder entry.
  intervals=[(-.82,-.29),(.29,.82)] if y<0 else [(-.82,.82)]
  for x0,x1 in intervals:
   beam('Lookout handrail',(x0,y,1.92),(x1,y,1.92),.11,m['warm wood'])
   for x in [x0,(x0+x1)/2,x1]:beam('Safety baluster',(x,y,1.56),(x,y,1.91),.065,m['wood'])
 for x in [-.81,.81]:
  beam('Side handrail',(x,-.72,1.92),(x,.72,1.92),.11,m['warm wood'])
  for y in [-.49,0,.49]:beam('Safety baluster',(x,y,1.56),(x,y,1.92),.065,m['wood'])
 # Light blue-grey canopy roof fits silhouette. Open sides keep watch role visible.
 roof(m,1.12,1.97,2.69,2.17,['blue1','blue2','blue3'])
 # Ladder leaning from soil to platform entry.
 for x in [-.23,.23]:beam('Ladder rails',(x,-1.30,.18),(x,-.74,1.59),.075,m['warm wood'])
 for j in range(6):
  t=(j+1)/7;y=-1.30+.56*t;z=.18+1.41*t
  beam('Ladder rung',(-.23,y,z),(.23,y,z),.065,m['wood'])
 # Functional lookout bell and little pennant, no proprietary crest.
 beam('Bell hanger',(0,.52,2.12),(0,.52,2.30),.04,m['iron'])
 bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=.15,radius2=.065,depth=.20,location=(0,.52,2.01))
 assign(bpy.context.object,m['brass']);bevel(bpy.context.object,.025)
 ell('Bell clapper',(0,.52,1.89),(.055,.055,.07),m['iron'])
 beam('Pennant staff',(.92,.60,2.21),(.92,.60,2.97),.05,m['wood'])
 mesh('Plain warm triangular watch pennant',[(.92,.60,2.92),(1.44,.60,2.78),(.92,.60,2.60)],[(0,1,2)],m['cloth red'],0)
 # Stowed supplies below, readable at mobile distance.
 box('Watch supply crate',(.55,.38,.31),(.45,.43,.38),m['warm wood'],.055)
 for x in [.41,.69]:box('Crate band',(x,.38,.52),(.045,.43,.045),m['wood'],.015)
for key,fn,sc,z in [('guard_post',guard,4.75,1.43),('bakery',bakery,5.45,1.25)]:render(key,fn,sc,z)
