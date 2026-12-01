"""Blockbound wearable armor, hand-drawn in voxel rows on the blocky R15 frame.

One voxel is 0.125 studs. Half-patterns run from centre seam outwards.
Limbs run from inner edge outwards. Letters select materials and relief.
"""
from pathlib import Path
import struct
import armor

OUT = Path(__file__).resolve().parents[1] / 'vox' / 'Signature'
REFERENCE = ('Crimson','Gold','Cactus','Magma')
# lining, shade, plate, light plate, binding, accent, highlight
PALETTES = {
'Crimson':'1b1423 422333 743649 ab5867 55243a cd5467 e2d5d9',
'Gold':'231427 672531 b95b23 e99832 8d3829 f5c33b fff1b7',
'Cactus':'12232c 163e33 286737 468b39 806b4c b63f48 8dc04c',
'Magma':'1c132a 37162e 61213f 8d3651 4a2141 df6454 f1b470',
'Cloth':'343447 494b60 8a9baa b1bec4 685951 af895e e8d4af',
'Leather':'2f2527 53382b 825536 b38152 62402e ba9563 e5ba83',
'Tin':'30353a 505b60 869093 b6c0bd 5b514a a08f76 e2e1d4',
'Copper':'292c32 593c38 995936 c98149 58473b 54877c e6ba80',
'Bronze':'352331 62412f 9d6938 cb944f 732e35 b5463e e5b674',
'Iron':'242730 464751 757984 a4abb2 514039 827160 d3d3cc',
'Lead':'252434 414251 626475 848798 393747 9b774f c9ac79',
'Silver':'302d42 50516a 9aa1b6 c1cbd7 4e4a67 7887aa eae6dd',
'Platinum':'1c2939 425168 8cabbc bed4db 354966 547eae e6eded',
'Emerald':'10282b 104537 087c50 42ae70 92754a 18a764 b6f7bb',
'Jade':'202e34 2b504c 518774 86b99c 927652 629b80 d6ead0',
'Mage':'241d36 3c3156 65538b 8979aa 5b4267 be9958 b9dbd5',
'Cobalt':'172236 293c61 355990 6087b4 354155 639ec0 b6d4db',
'Mythril':'193137 315764 4e8593 86b7bd 36545c 85d3cc d8e6ce',
'Frost':'142d45 284d68 4087a9 95d5ec 586e80 65bdd8 eafaff',
'Corrupted':'272033 42304d 6b4a70 956b8c 4d4359 8a9a54 c9c985',
'Hallowed':'28243a 584c62 c8ae83 f3dfb9 6f3044 dda648 fff2c8',
'Void':'100f27 27253f 44375f 9681b9 38405c 9c9fe2 dae8ff'}
INK = dict(zip('dbmltag',range(1,8)))

def rows(pattern):
    result=[]
    for word in pattern.split():
        motif,_,count=word.partition(':')
        result.extend([motif]*int(count or 1))
    return result

# Exact front elevations of the four source suits. Dark cells in a visor
# stay recessed; trim cells stand proud. Dots define the external silhouette.
HEAD={
'Crimson':'g..... gg.... ggmmb. ggmbbm gmggbm ggdggm gdddg mdddg mdddg mbdgg bmmgm',
'Gold':'ggm... ggllm. gllalm gllllm aaaaaa ddddbb ggtllm amttlm mmllmb .mllmb',
'Cactus':'aaattb aaattb mmmmmm llggmb lgggmb lgdgmb lgdgmb lgdgmb lgdgmb lgdgmb .gggmb',
'Magma':'....bm ....mm ...bmm agbmm. agbmb. agmmmb agbmbb gdaaam ddbbbb abdbbm mbdbbm',
}
# Rows below use consistent spacing; each token draws one elevation.
CHEST={
'Crimson':'dd..bbbb dbbbmmmm bttmmllm bbttmmmb ggggtmmb dddgtmmb dmdgmbbd dddgmmmd ggggmmmd bbttbbbd bbmmmbbd bbbbbbbd gggttttt gdbbbbbb ggtttttt',
'Gold':'dd..ttmb ddddttmm adddmlll gaadmlmm gllammmb gllllmmb gllllmmb gllmmmmb gllmmmmb gllmmmmt gllmmttb gllmttbb aattttaa aaabbbtt ttmmmmmb',
'Cactus':'dd..bbbb ddddbbbb lddmtmbb lddmtmmb lddmtmlb lddmtmmb lddmtmbd lmdmtmbd lmdmtmbd lmdmtmbd lmdmdmbd lmdmddbd lmdbbbbb lmbbtttt lmbbbbbb',
'Magma':'dd..bbbb dddbbmmm bbmmmltm mmlltmmb mmagmbbm matmmmtb dbbmmmla ddbmmmtb mmmbbbbd mmmtbbmd bggtbbmd bggtbbmd mmbttttt mmbbbbtt mmmmbbtt'}
# The arm drawing is the entire right arm, not a chest decal. Its outer
# edge and top step independently, and the whole object is mirrored at export.
ARMS={
'ram':'..bbmmm... .bmmmllm.. bmmmmlllm. bmmmbblllm mmbbbbmllm mmtggtmmmb mmbggmmmbb bbbbbmmbb. dbbttttb.. dddbbbdd.. dbbmmmbb.. dbmmmlmb.. bbmllmmb.. ttmmmmmb.. bbtttttb.. .bmmmmbb.. .bbdddbb..',
'sun':'..bbb..... .bbttm.... bttmmmm... bmmmallm.. bmmmaallm. bttmmaaam. bbttmaaaa. bbbttmmaa. ddbbbbtt.. ddttmmmb.. dtmmmaab.. bmmmaaaa.. bttmmaaab. bmmllmmab. ttaaaatt.. bttmmtbb.. .bbdddbb..',
'pad':'......m... .....mmb.. ...bbmmb.. .bbmmmmb.. bbmmllmbb. bmmmbbmmb. bbmbtaamb. bbmmtgamb. bbmmbttbb. dbbbbbbb.. dddbbddd.. dbmmlmmb.. dbmllmmb.. bbmllmmb.. bbbmmmlb.. bbbttttb.. .bddddbb..',
'basalt':'..bbbm.... .bbbmmm... bbbmmmmb.. bmmmtmmmb. bmmmtammb. bbbmmatmb. mmmmmbbtm. lmmmmmbbm. tttmmmlmb. dbbttttb.. ddbbbbdd.. bbbmmmtb.. bmmmtamb.. bmmllaamb. tttmmmmbb. bbtttttb.. .bbdddbb..'}
LEGS={
'ram':'dbmmbbmb dbmmbbmb dbmmbbmb dbmmbbmb dbbmbbmb dbbmbbmb bmmmmmlm bllllllm bttttttb dbbbbmmb dbmmbmmb dbmmbmmb bmmmmmlm bmmmttlm bgmmttgg',
'sun':'ddbtmtmb ddbtmtmb ddbtmtmb ddbtmtmb ddbtmtmb ddbbbtmb bbbmmmmm bmmmaaam bmmallam bbmaalam dbttmmmm dbbtmmmm bmmllmmm baaattam bttttttb',
'pad':'dbdtmmmb dbdtmtmb dbdtmtmb dbdtmtmb dbbtmmmb dbbtmmmb bbbmmmmb bttttttb ddbbbmbb ddbmmmmb dbbmmlmb dbbmmlmb bbbmmlmb bbmbtlmb bgmmtlmg',
'basalt':'mmttbbmm mmttbbmm mmttbbmm mmttbbmm mmttbbmm bbttbbbb ggtttggg bbbbbbbb dbbmmbmb dbtmmlmb bmtamlmb bmmbammb bmmmtmmb bllmtmmb bbbtttbb'}

# Each descendant has its own head, body, shoulder contour and greave.
# The source cut is reused for how plates meet at the elbow and knee.
# name: source, helmet (centre out), chest, shoulder construction, shin detail.
DESIGNS={
'Cloth':('pad','mm.... mmmml. llmmml mmmlmm ttmmmm dd..mm dd..mm ttmtmm mmttmm .mmmmb','dd..mbbb ddmmmlmm mmlttmmm lttmmmbb ttmmmbbb mmmbbbbb mmbbmmmb mmmltmmb mmlttmmb mlttmmbb ttttbbbb ttmmmmmb bbmmmmbb mmmbbbbb mmmmbbbb','wrap','wrap'),
'Leather':('sun','mmm... mmmmmb lmmmmm tttttt ddmmmb dd..mb dd..mb dd..tb ....tb','dd..mmmm ddmmmbbb bmmllmmm mmllmmmb mllmmmm tttmmmmb mtttmmmb mmtttmmb mmmtttmb mmmmtttb mmmmmbtt bbmmmmmb aatttttt atbbtttb ttttbttb','hide','strap'),
'Tin':('ram','mm.... mmmm.. mmmml. lmmmmm llllll bbbbbb dd..bm dd..bm dd..bm ....bb','dd..mmmm ddbmmmmm mmmmllmm mmmmmmmb lllllllm bbbbbbbb mmmmmmmm mmmmmmmb lllllllm bbbbbbbb mmmmmmmb mmmmmmmb tttttttt tbbbbbbt bbmmmmmb','shelf','strip'),
'Copper':('ram','mm.... mmmmmb llmmmb tttmmm alataa alddam alddam alaamm tttmmm .mmmbb','dd..bbmb btttmmmm mmmtmmmb mmmlmtmb mbbmmmmb mtammmmb mtammmmb mttmmmmb mmmmmmmb mmmmmmbb llllllmb bbbbbbmb bttttttb ttbbtttb bbbbbbmb','rivet','ring'),
'Bronze':('sun','aa.... aat... aatmm. aatmmm mmmmmm tttttt mdddbm mdddmm mddmmm .ddtmm ..dtmb','dd..mmmm ddmmmlll mmmlllmm mlmmmmmb mllmmmmb mmmmmbbb bbbbmmmb mmmlmmmb mmmlmmmb mmmmmbbb bttttttb tttttttt mmttmmtt mmttmmtt mmttmmtt','crest','leaf'),
'Iron':('ram','ll.... lmmb.. lmmmmb mmmmmm mllmmm lbdddb lmdddb lmddmb mmbmmb bmbmmb .bbmbb','dd..bmmm ddbmmmmm mmmlmmmm lmmmllmm mmmlmmmm mmmmmmmm mmmmmbbb mmmmbbbb mlmmmbbb mlmmmbbb mmmmmmmb bbbmmmmb tttttttt ggtttttt bbmmmmmb','ridge','keel'),
'Lead':('basalt','mmmm.. mmmmmb mmmmmb bllllb bdddbb mmmmmm bbmmmb bbtmbb bbtmbb bbbbbb','dd..bbmb bbbbbbbb mmmmmmmm mlbbmlbm mlbbmlbm mlbbmlbm mlbbmlbm mlbbmlbm mlbbmlbm mmmmmbbm bbbbbbbb bmmmmmmb bttttttb bbttttbb bbbbbbbb','block','slab'),
'Silver':('sun','....l. ...ll. ..mmll .mmmll lmmmml mlllmm ddmmml dddmml dd.mml ...ml.','dd..bbml ddbbmmll mmmlllml mmlllmmm mlllmmmb lllmmmmb llmmmmbb lmmmmbbb mmmmbbbb mmmmbbbb mmmbbbmb mmbbbmmb gttttttt gbbttttb tbbbbbbb','swept','leaf'),
'Platinum':('sun','aa.... aamm.. almmm. mlmmml lmmlll llllll ddddbb mlmmml lmllmb .llmmb ..lmmb','dd..bbmm ddbbmmll mmllllmm llmmmmlm mmmmmlmm mmmmlmmm mmmlmmmb mmlmmmbb mlmmmbbb lmmmbbbb lmmbbbmb mmbbbmmb tttttttt ggbbtttb bbmmmmbb','prism','keel'),
'Emerald':('pad','gg.... ggm... gllmm. mllmmm mgllmm ddggmb mddgmb lmdmmb .mlmmb ..llmb','dd..bbmb ddbmmmml mmmlmmll mlgglmmm lgagglmm lgagglmb mlgglmmb mmlmmmmb mmmbmmmb mmbbmmmb mbbbmmmb bbmmmmmb tttttttt aatttttb bbbbbbbb','facet','gem'),
'Jade':('sun','mm.... mmmm.. llmmmb mlllmm tttttt ddddbb mddmmm mlmmmm .mlmmb ..mmmb','dd..bbmm ddmmlllm mmllmmml llmmmtmm mmmmttmm mmmttmmm mmttmmmb mttmmmmb ttmmmmbb tmmmmbbb mmmmmbbb bbbmmmmb tttttttt ggtttttb bbmmmmmb','tile','tile'),
'Mage':('pad','m..... mm.... mmm... mmmm.. lmmbb. mmmmmb aaaaaa tttttt dd..mb dd..mb dd..mb','dd..bbbb ddbbbmmm tmmmmmmb atmmmmlm tatmmmmb mtatmmmb mmtttmmb mmmtmmmb mmmtmmmb mmmtmmmb mmmtmmmb mmmtmmmb mmmtmmmb mmmtmmmb mmmtmmmb','mantle','wrap'),
'Cobalt':('ram','mm.... mmmm.. lmmmmb mmmmmm bllllm aaaaal ddddbb bmmmmb mmmmmb .bbbmb','dd..bbmb ddmmmmml mmlmmmll mmllmmlm mmmllllm mmmmaalm mmmaammb mmaammmb maammmmb aammmmbb mmmmbbbb mmbbbbmb tttttttt tbbttttb bbbmmmmb','wedge','strip'),
'Mythril':('sun','...l.. ..ml.. .lmml. lmmlll mmmllm llmmll dddmml ddmmml .dmml. ..ml..','dd..bbml ddbbmmll mlmmlllm mllmllmm mmllllmm mmmlllmb mmmlmmbb mmlmmmbb mlmmmbbb lmmmbbbb mmmmbbbb mmmbbbmb gttttttt ggbbtttb bbmmmmbb','swept','keel'),
'Frost':('pad','...g.. ...gg. ..mlg. llmmll ggglll ggmgmm bddgmm dd.ggm dd..gm ....g.','dd..bbgg ddbbgggg ggggggll gggglglg gglglgmg mlmgmmmb mmmmmtmb mmmmmtmb mmmmtmmb mmmtmmmb mmtmmmmb mtmmmmmb tttttttt ttbbtttb bbbmmmmb','fur','ring'),
'Corrupted':('pad','...mm. ..mmml .mmlmm mmammm allmml mmmbbb dd..bb ad..mb dd.adb ...bmb','dd..bbmb ddbmmmmm mmmllmmm mmllmmmb mlmmmbbb mmmmbbmb bbmmmmlm bbammlmm bammlmmb mmmlmmmb mmmmbbmb mmmbbaab bbbbaabb bbbaaabb bbmmmmmb','spore','root'),
'Hallowed':('sun','..gg.. .g..g. g.mm.g gmmm.g tlmmmt lllmmm ddddbm mdddml mmddml .mlmml ..mlmb','dd..bbgg ddbbgglm gggllmmm llmmmmlm mlttmmmb mmtltmmb mmtgtmmb mmmttmmb mmmmmmmb mmmtmmmb mmmtmmmb mmmtmmmb tttttttt mmmtmmmb mmmtmmmb','mantle','leaf'),
'Void':('basalt','....m. ...mm. ..mbb. mmmbbb mmmmbb bbbbmb bbaabb badabb bbaabb bbbbmb .bbmbb','dd..bbmb ddbbbmmb mmbbmmml mbbmmmlm bbmmmmbb bmbaabmb mbaddamb mbaddamb bmbaabmb bbmmmmbb bmmmmbbb mmmmbbbb bbmmmbbb bbbmmmbb bbbbmmmb','crescent','gem'),
}

# Shoulder cross-sections. Repeated rows make broad unbroken planes.
SHOULDERS={
'wrap':'..mmm.. .mmmmlm mmmmmml mllmmmm ttttttt bbbbbbb',
'hide':'..ttm... .tmmmlm. tmmmmlmm tmlmmmmb tmmmbbbb btttttbb',
'shelf':'........ .mmmmmm. lllllllm mmmmmmmm bbbbbbbb .llllllm .mmmmmmm .bbbbbbb',
'rivet':'..mmm... .lmmmml. mmmmmmml mmmaammm mmmgammmb mmmmmmbb .ttttttb',
'crest':'..ttm... .ttmmlm. tmmmmlmm llmmmmmb bmmmmmbb .tttmtbb',
'ridge':'..ll.... .mmllm.. mmmlmmm. lmmmllmm mmmbbllm bbbbbmmm .lllllmm .mmmmmmb',
'block':'..mmmmmm .mmmmmmmb mmmmmmmmb mllbbllmb mmmbbmmmb mbbbbbbbb .mmmmmmmb .bbbbbbbb',
'swept':'.......l ......ll ....mmll ..mmmlml .mmlmmml mllmmmbb mmmbbbbb .tttbbb.',
'prism':'....l... ...lll.. ..llmll. .llmmmll llmmmmlm mmmmmlmb bbbblmbb .bbtmbb.',
'facet':'.....g.. ....ggl. ..mgggl. .mmgglm. mmmllmmb mmlmmbbb .mmbbbbb',
'tile':'..mmm... .mllllm. mmmmmmlm mmmmmmmm .ttttttb .mmmmmlm .mmmmmmm .ttttttb',
'mantle':'..mmm... .mmmmml. mmlmmmlm mmmllmmm tmmmllmb .ttmmlmb ..tttmbb',
'wedge':'..mm.... .mmmm... mmmllmm. mmmaaaml mmmmmaal mmmmmbba bbbbbbbb',
'fur':'..llg... .lggggg. lggggggg ggglgllg gglgmgmg .gmgmgmg ..mg.m..',
'spore':'.....mm. ...ammml ..mmmmml bbbbbbbb ..mmmb.. .mmmaam. mmmmmmml bbbbbbbb',
'crescent':'......m. .....mb. ....mbb. ...mbbb. .mmbbbm. mmbbbml. mbbmlm.. .mmmb...'}
SHINS={
'wrap':'bbtttttb btttttbb ttbbbbmt bbbbmttb bbmtttbb bmtttbbb bbbbbbmb bmmmmmmb',
'strap':'bbtmmmtb bbtmmmtb btttttat bttttttt bbtmmmtb bbttttat bbbmmmmb bmmmmmmb',
'strip':'bbmllmbb bbmllmbb bbmllmbb bbmllmbb bbmllmbb bbbllmbb bbbmmmbb bbbmmmmb',
'ring':'bbmmmmmb bllmmmmb bbbmmmmb tttttttt bmmmmmmb bmmmmmmb tttttttt bbbmmmmb',
'leaf':'bbbmlbbb bbmllmbb bmmlmmmb bmmlmmmb bbmlmmmb bbbmlmbb bbbmmmbb bbbbmbbb',
'keel':'bbmllmbb bmmllmmb bmmllmmb bmmllmmb bbmllmmb bbmllmbb bbbllmbb bbbmmmbb',
'slab':'bbmmlmmb bmmlmlmb bmmlmlmb bmmlmlmb bmmlmlmb bmmmmmmb bttttttb bmmmmmmb',
'gem':'bbbggbbb bbmggmbb bmggggmb bmggggmb bbmggmmb bbbggmbb bbbmmmbb bbbmmmmb',
'tile':'bbbbmmbb bmmlllmb bmmmmmmb bttttttb bmmlllmb bmmmmmmb bttttttb bbbmmmmb',
'root':'bbbmmmbb bbmmbbbb bmmbbamb bmmbammb bmmammmb bbmmmmbb bbbmmbbb bbbmmmbb'}

BASE={'Crimson':'ram','Gold':'sun','Cactus':'pad','Magma':'basalt'}
def patterns(name):
    if name in REFERENCE:
        base=BASE[name]
        return [rows(p) for p in (HEAD[name],CHEST[name],ARMS[base],LEGS[base])]
    base,head,chest,shoulder,shin=DESIGNS[name]
    if name=='Void':
        head='ll.... mlm... mmllm. mmmlmb bddmlb ddddlb ddddlb dddmlb ddmml. .bml..'
        chest='dd..bbml ddbbbmll bbbbbllm mbbbbmlm mlbbbmmb mmlbmmbb bmmlmbbb bbmlmbbb bbmllmbb bbbmlmbb bbbbmmbb bbbbmmbb bbbmlmbb bbbllmbb bbbmbbbb'
        shoulder='mantle';shin='keel'
    elif name=='Hallowed':
        head='aa.... aalm.. lllmml glllml ddddbm ldddml mlddml .lmmlb ..lmbb'
        chest='dd..aall ddaallll aalllllm llllllmm mmlllmmb mllllmmb llmmmtmb llmmtmmb lmmtmmmb lmtmmmmb ltmmmmmb tmmmmmmb aaaaaaaa bttttttb bbttttbb'
    elif name=='Mage':
        chest='dd..bbmb ddtmmmml dtammlmm tammlmmm mmmlmmbb mmlmmmbb mlmmmmbb mmmmmbbb mmmmbbbb bmmmbbb. bmmmbbb. btttttb. atttttb. aaabbbb. bbtbbb..'
    elif name=='Frost':
        head='..gl.. .gglm. lllmlg mmlllg ddallm ddaaml bddmml mlmgml .llglm ..lgl.'
    arm=rows(SHOULDERS[shoulder])+rows(ARMS[base])[-9:]
    leg=rows(LEGS[base])[:5]+rows(SHINS[shin])+rows(LEGS[base])[-2:]
    return rows(head),rows(chest),arm,leg

def section(name,kind,sprite):
    """Chamfered sections around the R15 limb; the face sits on stepped relief."""
    cells={}
    centre=kind in ('head','torso')
    inset={'head':0,'torso':0,'arm':8,'leg':0}[kind]
    floor={'head':31,'torso':16,'arm':15,'leg':0}[kind]
    for row,pattern in enumerate(reversed(sprite)):
        z=floor+row
        for i,material in enumerate(pattern):
            if material=='.':continue
            x=i+inset
            if kind=='head':
                # Hollow helmet around a 1.2-stud blocky head.
                depth=6
                if row>=len(sprite)-2 and name!='Cactus':depth-=1
                if row>=len(sprite)-3 and i>=4 and name in ('Magma','Void','Mythril','Silver'):
                    depth=3
                centreline=0
            elif kind=='torso':
                depth=5 if 4<=row<=12 else 4
                centreline=0
            elif kind=='arm':
                depth=6 if row>=9 else (5 if row<=6 else 4)
                centreline=0
            else:
                depth=5 if row<4 or 6<=row<=8 else 4
                centreline=1 if row<3 else 0
            side=(len(pattern.rstrip('.'))-1-i)
            chamfer=int(side<=1)+int(side==0)+int(side==0 and depth>=6)
            # Clip the top and bottom corners of the solid in depth as well
            # as in elevation. Keep thin decorative points and cactus cap.
            end=min(row,len(sprite)-1-row)
            if end<2 and name!='Cactus' and kind in ('head','arm','leg'):
                chamfer+=int(end==0 or side<2)
            if not centre and i==0:chamfer=max(1,chamfer)
            bevel=max(2,depth-chamfer)
            front=centreline+bevel
            back=centreline-bevel
            if material in 'db':front-=1
            if material in 'gat' and (kind!='head' or name!='Cactus'):front+=1
            if kind=='arm' and row>=9:
                front+=1
                if name=='Crimson' and side>0 and 1<i<7:front+=1
            if kind=='head' and name=='Crimson' and material in 'gm' and i<2:front+=1
            if kind=='torso' and row>1 and i<=4 and material not in 'db':front+=1
            if kind=='head' and name=='Magma' and row>=len(sprite)-4:
                # Taper each horn in depth as well as in front elevation.
                back,front=(-2,1) if row>=len(sprite)-2 else (-3,2)
            if kind=='head' and name=='Crimson' and row>=len(sprite)-2:
                back,front=(-2,4)
            if kind=='head' and name=='Cactus' and row==len(sprite)-1:
                back,front=-6,6
            if kind=='leg' and i==0 and row<4:
                # Separate the two boots in the neutral pose.
                continue
            for y in range(back,front+1):
                if kind=='head' and i<5 and -4<=y<=4 and row<min(8,len(sprite)-2):
                    continue
                # Continue major color bands over side edges, with a quiet back.
                if y>=front-1:color=material
                elif -bevel+2<=y<=bevel-2 and side<=1 and kind in ('arm','leg'):
                    # Readable side returns on cuffs and lames, with one
                    # binding line and a broad plane of the face material.
                    color=material if material in 'bmtla' else 'b'
                    if kind=='arm' and row in (3,9):color='t'
                elif y<=back+1:
                    color=material if material in 'dbmt' else 'm'
                elif material in 'db':color=material
                elif material in 'tg' and len(set(pattern.strip('.')))==1:color=material
                else:color='b' if material=='t' else 'm'
                if kind=='head' and name=='Cactus' and row==len(sprite)-1:
                    color='a' if i<5 else 't'
                cells[x,y,z]=INK[color]
    if kind=='head':
        # The face opening and visor pattern stop at the temples. The nape
        # is a continuous overlapping shell, shaped separately from the mask.
        for z in range(32,39):
            for x in range(5+int(z>=34)):
                back=-5-int(1<=x<=3 and 34<=z<=37)+int(x>=4)
                color='b' if z==32 or z==35 else 'm'
                if name=='Cactus':color='b' if x in (1,4) else 'm'
                if name in ('Void','Mage'):color='b' if x<2 else 'm'
                for y in range(back,-2):cells[x,y,z]=INK[color]
        # Cover protruding visor-coloured samples on the back of the shell.
        for (x,y,z) in cells:
            if y<=-3 and 32<=z<39 and cells[x,y,z]==INK['d']:
                cells[x,y,z]=INK['b']
    return cells

def finish(name,pieces):
    def pair(part,x,y,z,color):
        pieces[part][x,y,z]=INK[color]
        pieces[part.replace('Right','Left')][-1-x,y,z]=INK[color]

    # A concealed inner crown carries the cheek plates and crest. Preserve
    # the face opening, and keep the lining behind the colored exterior.
    head=pieces['Head']
    for x in range(-6,6):
        for y in range(-5,6):
            for z in range(33,39):
                temple=x in (-6,5)
                if z==38 or temple or y==-5 or (y==5 and z==36):
                    head.setdefault((x,y,z),INK['b'])
    # The four examples have different waist treatments: square clasp,
    # narrow girdle, exposed plant ribs, and split hanging hip plates.
    skirts={'Magma':(5,8,5,'m'),'Gold':(1,3,2,'t'),
            'Cloth':(0,6,3,'m'),'Bronze':(0,7,4,'t'),
            'Hallowed':(1,4,5,'l'),'Silver':(4,7,3,'b'),
            'Void':(4,7,4,'b'),'Platinum':(5,7,3,'m')}
    if name in skirts:
        start,end,fall,color=skirts[name]
        for x in range(start,end+1):
            if name=='Bronze' and x%3==2:continue
            bottom=16-fall+int(x in (start,end))
            for z in range(bottom,17):
                for y in (5,6):
                    edge=z==bottom and name in ('Magma','Silver','Hallowed')
                    pair('LowerTorso',x,y,z,'a' if edge else color)
    if name=='Jade':
        # A polished pierced jade disc on a muted silk cuirass.
        for x in range(4):
            for z in range(22,29):
                radius=(x+.5)**2+(z-25)**2
                if 2<=radius<=12:
                    for y in (6,7,8):
                        pair('UpperTorso',x,y,z,'l' if z>=26 else 'm')
    if name=='Tin':
        for x in range(8):
            for y in range(-6,7):
                if x+abs(y)<13:pair('Head',x,y,37,'l' if y>=5 else 'm')
    if name=='Corrupted':
        for x in (3,4,5):pair('Head',x,5,32,'b')
        pair('Head',5,5,33,'b')
    if name=='Mage':
        for x in range(8):
            for y in range(-7,8):
                if x+abs(y)<13:pair('Head',x,y,35,'t' if y>=5 else 'b')
    if name in ('Copper','Lead'):
        for x in range(2,7):
            for y in range(-8,-3):
                for z in range(21,30):
                    if x in (2,6) and y==-8:continue
                    pair('UpperTorso',x,y,z,'t' if z in (22,28) else 'm')


# Additional volume is sculpted in the same coarse grid as the front patterns.
# All details are authored on the right half and reflected with their colors.
def ornaments(name,pieces):
    import math
    def put(part,x,y,z,c):
        x,y,z=round(x),round(y),round(z)
        if x<0:return
        if part=='UpperTorso' and y<=-6:
            for inside in range(y+1,0):
                if (x,inside,z) in pieces[part]:break
                pieces[part][x,inside,z]=INK['b']
                pieces[part][-1-x,inside,z]=INK['b']
        pieces[part][x,y,z]=INK[c]
        pieces[part.replace('Right','Left')][-1-x,y,z]=INK[c]

    def line(part,points,c,r=0):
        for a,b in zip(points,points[1:]):
            steps=max(1,max(abs(n-m) for n,m in zip(a,b))*2)
            for i in range(int(steps)+1):
                x,y,z=[m+(n-m)*i/steps for m,n in zip(a,b)]
                for dx,dy,dz in [(0,0,0)]+([(1,0,0),(0,0,1),(0,1,0)] if r else []):
                    put(part,x+dx,y+dy,z+dz,c)

    def relief(part,cx,z0,pattern,depth,back=4):
        # Decorated tapered plate, with its darkest recess one voxel shallower.
        for j,row in enumerate(pattern.split()):
            for i,c in enumerate(row):
                if c=='.':continue
                x=cx+i;z=z0-j
                front=depth-int(c in 'db')
                for y in range(back,front+1):
                    put(part,x,y,z,c if y>=front-1 else 'b')

    def shell(part,cx,z0,rx,ry,slope,layers,colors):
        # Curved overlapping lames; the outer rim descends around the deltoid.
        for j in range(layers):
            w=rx-j*.55;d=ry-j*.25
            for x in range(max(0,int(cx-w)),math.ceil(cx+w+1)):
                for y in range(-math.ceil(d),math.ceil(d)+1):
                    u=(x-cx)/w;v=y/d
                    q=abs(u)**2.8+abs(v)**2.8
                    if q>1:continue
                    z=round(z0+j*2.2-slope*(x-cx)+1.8*(1-q)-.9*abs(v))
                    top=colors[j%len(colors)]
                    for dz in (-2,-1,0):
                        c='b' if dz==-2 else top
                        if dz==-1 and q>.63:c='t'
                        if dz==0 and .66<q<.91 and y>1:c='l'
                        put(part,x,y,z+dz,c)

    def jewel(part,cx,z0,rx,rz,depth,kind):
        # Front-cut emerald has a table and angled planes. Jade uses an
        # elliptical dome with a broad milky band across the polished surface.
        for x in range(max(0,math.floor(cx-rx)),math.ceil(cx+rx)+1):
            for z in range(math.floor(z0-rz),math.ceil(z0+rz)+1):
                u=(x-cx)/rx;v=(z-z0)/rz
                q=(max(abs(u),abs(v),(.92*abs(u)+.92*abs(v))) if kind=='cut'
                   else math.sqrt(u*u+v*v))
                if q>1:continue
                height=round(2.5*(1-q)) if kind=='cut' else round(2.4*math.sqrt(max(0,1-q*q)))
                c='t' if q>.85 else 'm'
                if q<=.85:
                    if kind=='cut':
                        # Broad table with triangular crown and pavilion facets.
                        c='a' if abs(u)+abs(v)*.6<.39 else 'l' if v>abs(u)*.65 else 'm' if v>-.05 else 'b'
                        if .42<v+.62*abs(u)<.66 and v>0:c='g'
                    else:c='g' if .28<v+.32*u<.49 else 'l' if v+.32*u>.07 else 'm'
                for y in range(depth-3,depth+height+1):put(part,x,y,z,c if y>=depth else 't')

    def shard(part,base,tip,w):
        x,y,z=base;tx,ty,tz=tip
        for zz in range(z,tz+1):
            f=(zz-z)/max(tz-z,1);r=max(.53,w*min(1,(1-f)*1.8))
            cx=x+(tx-x)*f;cy=y+(ty-y)*f
            for xx in range(round(cx-r),round(cx+r)+1):
                for yy in range(round(cy-r),round(cy+r)+1):
                    dx,dy=xx-round(cx),yy-round(cy)
                    if abs(dx)+abs(dy)<=r+.2:
                        put(part,xx,yy,zz,'g' if f>.8 else 'l' if dy>0 else 'a' if dx>=0 else 'm')

    head='Head';body='UpperTorso';waist='LowerTorso';arm='RightUpperArm'
    cuff='RightLowerArm';thigh='RightUpperLeg';shin='RightLowerLeg';foot='RightFoot'
    if name=='Crimson':
        shell(arm,13,27,6.3,6.2,.43,2,'bm')
        # The bloodstone sits inside an octagonal silver bezel on two chains.
        for x in range(5):
            for z in range(20,30):
                d=math.hypot(x+.5,z-24.5)
                if d>4.35:continue
                c='b' if d>3.8 else 'g' if d>2.9 else 'd' if d>2.1 else 'a' if z>=24 else 'm'
                for y in range(5,10+int(d<2)):put(body,x,y,z,c if y>=8 else 'm')
        line(body,[(7,5,30),(5,7,29),(3,8,28)],'g')
        relief(cuff,9,22,'..btttb. .bmmmmlb bmlmmllb bbmmmaab .tttttb.',7)
        relief(thigh,1,15,'bbmmmm. bllmmm. bmtmmb. bmtmmb. .mtmb..',6)
        # An inset silver seam follows the front of the upper plate.
        # Keep its highlight subordinate to the pendant.
        for x,z in ((10,30),(11,30),(12,29),(13,29),(14,28),(15,28),(16,27)):
            face=max((y for xx,y,zz in pieces[arm] if xx==x and zz==z),default=None)
            if face is not None:put(arm,x,face,z,'g' if x in (11,15) else 'l')
        relief(shin,1,7,'bmmmll bmmllm bmtmmb bmtmmb .mtmb. .tttb.',6)
        for x in (2,5):
            for z in range(17,20):put(waist,x,6,z,'g' if z==19 else 'b')
        shell(shin,4,6,4.4,5.7,.18,1,'m')
    elif name=='Magma':
        shell(arm,12.8,28,5.9,5.9,.63,1,'m')
        shell(cuff,12.8,19,5.4,6,.24,1,'m')
        # Trace the basalt fissure directly in the sloped shoulder surface.
        for x,z in ((10,30),(11,30),(12,29),(12,28),(13,28),(14,27),(15,27),(16,26)):
            face=max((y for xx,y,zz in pieces[arm] if xx==x and zz==z),default=None)
            if face is not None:put(arm,x,face,z,'g' if (x,z)==(12,28) else 'a')
        relief(thigh,1,15,'..bbmm bmmmla mmmbbb mbbb..',6)
        relief(shin,1,8,'bbmmll bmmtam mmamb. mabbb. bbmm..',6)
        line(body,[(7,6,29),(5,7,27),(3,7,27),(2,7,25)],'a')
        relief(cuff,10,22,'..mmmmb. .mmllmmb .bbbaab. bmmmgaa. bmmmbbm. .ttttt..',7,5)
    elif name=='Void':
        # A recessed, uninterrupted star-mask inside a pale-edged veil.
        relief(head,0,40,'mmmlb. lmmlmb dmmmlb dddmmb ddddlb adddlb gdddlb dddmlb dddmb. ddmb..',7)
        for x in (0,1,2,3,4):
            bottom=12+int(x in (1,4))+2*int(x==2)
            for z in range(bottom,18):
                put(waist,x,5,z,'l' if z==bottom else 'b')
        # Open arcs sweep behind the collar like orbiting bands.
        for x in range(7,20):
            f=(x-7)/12
            z=round(28+6*f*f)
            for y in range(-4,0):
                put(arm,x,y,z,'l');put(arm,x,y,z-1,'m')
            if x in (9,16):put(arm,x,-2,z+1,'g')
        relief(body,0,29,'b.... ab... gab.. ggab. dgab. ddgab .dgab ..db. ...b.',8)
        for p,x,y,z in [(arm,13,5,28),(cuff,12,6,20),(shin,3,6,6),(body,5,6,26)]:
            put(p,x,y,z,'g');put(p,x,y,z+1,'a');put(p,x+1,y,z,'a')
        # A horizontal luminous circlet floats above a seamless hood.
        for x in range(8):
            for y in range(-6,7):
                q=((x+.5)/7.4)**2+(y/5.5)**2
                if .68<q<1.14:
                    put(head,x,y,44-round(y*.42),'a' if y<1 else 'g')
        relief(head,0,38,'b... db.. ad.. gd.. dd.. .d..',8,6)
        for x,y,z in [(1,6,39),(4,6,36),(5,5,33),(5,5,24),(7,4,22),
                      (11,5,29),(15,4,27),(4,5,5)]:
            p=head if z>=33 else (arm if x>=10 else body if z>10 else shin)
            put(p,x,y,z,'l')
    elif name=='Hallowed':
        # Crown with three rising points, a central sapphire, and an ermine mantle.
        for x in range(7):
            for y in range(-5,6):
                if x+abs(y)>10:continue
                if x>=5 or abs(y)>=4:
                    for z in (39,40):put(head,x,y,z,'a')
                    h=(4 if x<=1 or x==5 else 2 if x in (2,4) else 1)
                    for z in range(41,41+h):put(head,x,y,z,'g' if z==40+h else 'a')
        put(head,0,5,41,'t')
        shell(arm,13,26,7.5,7.3,.28,2,'al')
        relief(body,0,30,'dddllggg ddlllggg dllgalla llgallt. lgallt.. gallt... gllt.... allt....',7)
        jewel(body,-.5,25,2.7,3.4,8,'cut')
        for x in range(3,8):
            for z in range(10+(x-3)//2,19):
                put(waist,x,5,z,'a' if x in (3,7) else 't')
        for x in range(8):
            for z in range(14+x//2,31):
                put(body,x,-6,z,'a' if x==7 or z==14+x//2 else 't')
    elif name=='Frost':
        for x,y,z,dx,h,w in [(12,-1,29,1,6,2),(15,-1,27,3,7,2.1),(17,1,25,3,5,1.65)]:
            shard(arm,(x,y,z),(x+dx,y-1,z+h),w)
        shard(head,(4,0,38),(6,1,44),1.75)
        relief(body,0,29,'gllgllgg agllggll aaagllll llaggml. aglgmml. gllmlm.. .lmlb... .amb....',7)
        for p,x,z in [(cuff,12,21),(shin,3,7)]:
            relief(p,x-2,z,'gglll. .aggll ..aagm ...aml ....a.',6)
        for x in (1,4,7):
            for z in range(22+(x%3),27):
                put(body,x,7,z,'g' if z<24 else 'l')
    elif name=='Emerald':
        jewel(body,-.5,25,5,5.4,7,'cut');jewel(head,-.5,37,2.8,3.6,6,'cut')
        jewel(arm,14,28,4.3,3.9,6,'cut');jewel(shin,3.5,6,3,3.4,5,'cut')
        shard(arm,(15,-1,28),(18,0,34),2.1)
    elif name=='Jade':
        jewel(body,-.5,25,5,4.1,7,'polish');jewel(arm,13,27,4.8,3.3,6,'polish')
        jewel(cuff,12,20,3.1,2.3,6,'polish');jewel(head,-.5,38,2.6,2.2,6,'polish')
        relief(shin,1,8,'tmmmmt mgglmm mlmmmb mmmbbt bbbbb. .ttt..',5)
    elif name=='Mage':
        for x in range(8):
            for y in range(-4,6):
                if x+abs(y)<12:
                    put(waist,x,y,17,'t');put(waist,x,y,18,'b')
        for x in (2,3,4):
            for z in range(14+(x==4),19):
                put(waist,x,5,z,'a' if x==2 else 'm')
        relief(body,0,29,'ddtmmm dtammm atmmmb tmmmmb',6)
        put(waist,0,6,17,'a')
        line(body,[(6,5,28),(4,6,26),(3,6,23),(3,5,20)],'l')
        jewel(body,-.5,27,1.8,1.8,7,'cut')
    elif name=='Gold':
        shell(arm,13,26,6.5,6.7,.55,2,'tm')
        line(body,[(7,5,29),(4,7,28),(2,7,26),(0,8,26)],'a')
        relief(cuff,9,22,'...ttm. ..tmaa. .tmaaag .mllaam ttmmmt.',6)
    elif name=='Cactus':
        for p,x,y,z in [(arm,14,6,27),(body,4,6,21)]:
            for dx,dz in [(0,0),(-1,0),(1,0),(0,1),(0,-1)]:
                put(p,x+dx,y,z+dz,'g' if (dx,dz)==(0,0) else 'a')
    elif name in ('Iron','Lead','Platinum','Silver','Mythril','Cobalt','Bronze'):
        cut={'Iron':(6,2,.36,'bm'),'Lead':(7.1,2,.13,'bm'),'Platinum':(6.3,2,.48,'ml'),
             'Silver':(6.2,1,-.28,'l'),'Mythril':(6.3,1,-.39,'l'),
             'Cobalt':(6.9,2,.49,'bm'),'Bronze':(5.9,1,.26,'m')}
        w,n,slope,colors=cut[name];shell(arm,13,26,w,6.5,slope,n,colors)
        if name=='Bronze':line(head,[(0,-5,39),(0,-3,43),(0,2,44),(0,5,41)],'a',1)
        if name in ('Mythril','Silver'):line(arm,[(12,4,27),(16,3,30),(18,1,32)],'l',1)
        if name=='Platinum':jewel(body,-.5,26,2.9,3,7,'cut')
        if name=='Lead':relief(cuff,9,22,'bmmmlmml bmtmbmtm bmmbbmmb .tttttt.',7)
        if name=='Iron':relief(body,0,28,'llmmmmml lmmmmlmm lmmmlmmm lmmmbbmm lmmbb...',6)
        if name=='Cobalt':relief(cuff,10,21,'bmmmml mmmaal mmaaab bbtttb',7)
    elif name=='Leather':
        line(body,[(0,6,20),(3,6,23),(7,5,27)],'t',1)
        relief(waist,4,18,'tttb taab mmmb .bb.',5)
    elif name=='Cloth':
        relief(body,0,29,'mmmltttt lttmmmml tmmlllm. mlllmt..',6)
        for x in (2,5):
            line(waist,[(x,6,16),(x,6,14)],'l')
    elif name=='Tin':
        relief(body,0,26,'mmmmmmml lllllll. bbbbbbb.',6)
        for x in (3,6):put(body,x,7,26,'g')
    elif name=='Copper':
        for x in range(5):
            for z in range(32,40):
                r=math.hypot(x+.5,z-35.5)
                if r<4.4:
                    for y in range(5,8):put(head,x,y,z,'l' if r>3.4 else 'a' if x!=2 else 't')
        for x in (3,6):
            put(body,x,6,26,'g');put(cuff,x+8,6,19,'l')
    elif name=='Corrupted':
        for x,y,z,h in [(14,0,29,4),(16,-2,27,5),(5,-1,37,4)]:
            shard(head if x<8 else arm,(x,y,z),(x+1,y-1,z+h),1.65)

    # Carry selected materials around the back where they are prominent
    # on the worn character in third-person play.
    if name in ('Iron','Tin','Platinum','Lead','Crimson','Magma'):
        for z in (21,24,27):
            for x in range(7):
                y=-6-int(x<4)
                put(body,x,y,z-int(x>3),'m')
                put(body,x,y,z-int(x>3)-1,'b')
        if name=='Crimson':
            line(body,[(6,-5,30),(4,-6,28),(1,-7,27)],'g')
        elif name=='Magma':
            line(body,[(5,-6,29),(3,-7,27),(4,-7,25),(2,-7,24)],'a')
    elif name in ('Cloth','Leather','Bronze','Gold','Cobalt'):
        line(body,[(6,-4,29),(4,-6,27),(0,-7,23)],'t',1)
        line(body,[(0,-7,23),(4,-6,20),(6,-4,19)],'t')
    elif name=='Frost':
        for x in range(8):
            for z in range(24+x%3,30):
                put(body,x,-6,z,'g' if z==24+x%3 else 'l')
    elif name in ('Emerald','Jade','Mythril','Silver'):
        for x in range(7):
            z=24+round(x*.55)
            put(body,x,-6,z,'l')
            put(body,x,-6,z+1,'t' if name=='Jade' else 'm')
    elif name=='Mage':
        for x in range(6):
            for z in range(23+x//2,30):
                put(body,x,-6,z,'t' if z==23+x//2 else 'm')
    elif name=='Void':
        line(body,[(6,-5,29),(4,-6,27),(2,-6,28),(0,-6,24)],'m')
        for x,z in ((6,29),(2,28),(0,24),(4,21)):put(body,x,-7,z,'a')
    elif name=='Hallowed':
        for x in range(5):
            z=25-abs(x-2)
            put(body,x,-7,z,'a')
        line(body,[(0,-7,21),(0,-7,28)],'a')

def build(name):
    pieces={}
    for kind,sprite in zip(('head','torso','arm','leg'),patterns(name)):
        for (x,y,z),c in section(name,kind,sprite).items():
            if kind=='head':part='Head'
            elif kind=='torso':part='UpperTorso' if z>=19 else 'LowerTorso'
            elif kind=='arm':part='RightHand' if z<18 else 'RightLowerArm' if z<24 else 'RightUpperArm'
            else:part='RightFoot' if z<3 else 'RightLowerLeg' if z<9 else 'RightUpperLeg'
            pieces.setdefault(part,{})[x,y,z]=c
            opposite=part.replace('Right','Left')
            pieces.setdefault(opposite,{})[-1-x,y,z]=c
    finish(name,pieces)
    ornaments(name,pieces)
    # Leave the head and feet free. Light arm pieces have real openings
    # where the blocky avatar's skin or clothing is supposed to show.
    worn={}
    for part,cells in pieces.items():
        if part=='Head' or part.endswith('Foot'):continue
        trimmed={}
        for (x,y,z),color in cells.items():
            side=x if x>=0 else -1-x
            if part.endswith(('Arm','Hand')):
                if name=='Leather':
                    shoulder=z>=27 and (z>=30 or side>=13 or y>=4)
                    strap=z==25 and side<=16
                    bracer=18<=z<=21 and (side>=14 or y>=4 or z==19)
                    hand_tab=z==17 and y>=4 and 10<=side<=14
                    if not (shoulder or strap or bracer or hand_tab):continue
                    if side>=17 or abs(y)>5:continue
                elif name in ('Copper','Tin','Cloth','Jade','Silver'):
                    # Draw the outer shell closer to the wrist and shoulder
                    # while preserving the stepped edge and face decoration.
                    outer=15 if z<19 else 16 if z<27 else 17
                    if side>outer or abs(y)>6 or (z<23 and side==outer and abs(y)>3):continue
                    if name=='Copper' and z in (23,24) and side>=15:continue
            elif name=='Leather':
                if part.endswith('Torso'):
                    if z>=26 and side<z-25:continue
                    if z>22 and side>=7:continue
                    if 18<z<22 and side>4:continue
                    if y<-4 and z>20 and side!=max(0,min(6,z-23)):continue
                else:
                    # Thigh harness and front knee cup, tied over bare calves.
                    strap=z in (6,7,12,13)
                    cup=6<=z<=10 and 1<=side<=6 and y>=3
                    keeper=9<=z<=14 and side>=6 and abs(y)<=2
                    if not (strap or cup or keeper):continue
                    if strap and y>=3:color=INK['l' if side==5 else 't']
            elif name=='Copper':
                if part.endswith('Torso'):
                    if y<-5 or (z>=28 and side<z-27):continue
                    if side>=7 and z>23 and abs(y)>2:continue
                    if z in (21,26) and y==-5:color=INK['l']
                elif (z>10 and abs(y)>4) or (z<6 and side>=7):continue
            elif name in ('Cloth','Mage'):
                if part.endswith('Torso') and z>=28 and side<z-27:continue
                if name=='Cloth' and part.endswith('Leg') and z in (9,10):continue
            elif name in ('Tin','Bronze','Silver','Mythril','Jade'):
                if part.endswith('Torso') and z>23 and side>=7 and abs(y)>=4:continue
                if part.endswith('Leg') and side==7 and z>9 and abs(y)>=3:continue
            trimmed[x,y,z]=color
        assert trimmed, (name,part)
        worn[part]=trimmed
    assert len(worn)==12
    return worn

def write(name):
    pieces=build(name)
    chunks=[];placements=[]
    for part,cells in pieces.items():
        axes=list(zip(*cells))
        lo=tuple(min(v) for v in axes)
        size=tuple(max(v)-min(v)+1 for v in axes)
        models=bytearray()
        for (x,y,z),c in sorted(cells.items()):
            models.extend((x-lo[0],y-lo[1],z-lo[2],c))
        chunks.extend([armor._chunk(b'SIZE',struct.pack('<iii',*size)),
                       armor._chunk(b'XYZI',struct.pack('<i',len(cells))+models)])
        placements.append((part,tuple(a+b//2 for a,b in zip(lo,size))))
    def transform(i,child,attrs,frame,layer):
        return armor._chunk(b'nTRN',struct.pack('<i',i)+armor._dict(attrs)+struct.pack('<iiii',child,-1,layer,1)+armor._dict(frame))
    chunks.append(transform(0,1,{}, {},-1))
    count=len(placements)
    chunks.append(armor._chunk(b'nGRP',struct.pack('<iii',1,0,count)+struct.pack(f'<{count}i',*range(2,2+2*count,2))))
    for k,(part,pos) in enumerate(placements):
        i=2+k*2
        chunks.append(transform(i,i+1,{'_name':part},{'_t':'%d %d %d'%pos},0))
        chunks.append(armor._chunk(b'nSHP',struct.pack('<iiiii',i+1,0,1,k,0)))
    colors=[bytes.fromhex(c)+bytes([255]) for c in PALETTES[name].split()]
    chunks.append(armor._chunk(b'RGBA',b''.join(colors)+bytes(1024-4*len(colors))))
    (OUT/(name+'.vox')).write_bytes(b'VOX '+struct.pack('<i',150)+armor._chunk(b'MAIN',b'',b''.join(chunks)))

if __name__=='__main__':
    assert set(PALETTES)==set(armor.SUITS)|{'Cactus'}
    for name in PALETTES:write(name)

