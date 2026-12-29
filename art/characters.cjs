const sharp = require('sharp')
const fs = require('node:fs')
const path = require('node:path')

const directory = path.join(__dirname,'..','runtime','illustrations')
const art = path.join(__dirname,'..','art')
const outline = '#281e26'
const ochre = '#e99f35'
const ivory = '#ffefc4'
const coral = '#d84b39'
const teal = '#297773'
const skin = '#ffcd99'
const shadow = '#d8825f'
const palettes = {
  lin: {hair:'#292932',high:'#47505a',shade:'#191921',coat:'#87472e',light:'#c27943',dark:'#513433',trim:teal,accent:'#67c3aa'},
  man: {hair:'#904632',high:'#d37942',shade:'#552c29',coat:ochre,light:'#ffdb65',dark:'#ae542c',trim:coral,accent:'#ff9b68'},
}
const shape = (fill,points,width=3,stroke=outline) => '<path fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+width+'" d="'+points+'"/>'
const line = (points,width=2,color=outline) => shape('none',points,width,color)
const oval = (cx,cy,rx,ry,color,width=0) => '<ellipse cx="'+cx+'" cy="'+cy+'" rx="'+rx+'" ry="'+ry+'" fill="'+color+'" stroke="'+outline+'" stroke-width="'+width+'"/>'
const transform = (attr,content) => '<g transform="'+attr+'">'+content+'</g>'
const mirror = content => transform('scale(-1 1)',content)
const both = content => content + mirror(content)
const spark = (cx,cy,size,fill=ivory) => transform('translate('+cx+' '+cy+') scale('+size+')',shape(fill,'M0 -8Q1 -1 6 0Q1 1 0 8Q-1 1 -6 0Q-1 -1 0 -8Z',0))
const buckle = (cx,cy) => transform('translate('+cx+' '+cy+')',shape('#f4b549','M-7 -6L5 -7L7 5L-5 7Z',2.4)+shape('#6e3424','M-4 -3H3L4 3L-3 4Z',0)+line('M-6 0H0',1.7,ivory))
const starPin = transform('rotate(-12)',shape('#ffe690','M0 -11L3 -4L11 -3L5 2L6 10L0 6L-7 9L-5 1L-11 -4L-3 -5Z',2)+spark(-2,-2,.44,'#fff9d1'))
const scarfFolds = 'M-26 -7Q-17 1 -9 0M-6 3Q10 1 21 -4'
const svg = (contents,box,scale=2) => Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="'+box[2]*scale+'" height="'+box[3]*scale+'" viewBox="'+box.join(' ')+'"><g stroke-linejoin="round" stroke-linecap="round">'+contents+'</g></svg>')

function face(young,side,blink,hurt) {
  const cheek = oval(34,24,10,5,'#ed9273')+line('M28 23l1 3m4 -4l1 3m4 -4l1 3',1.25,'#b3554c')
  const eyes = (cx,flip=false) => {
    const base = blink ? line('M-10 2Q-1 -4 9 1',3.7) :
      oval(0,0,young?10:9,young?15:12,outline)+oval(-.2,4.4,6.3,7,young?'#ae542b':'#418780')+
      oval(.3,-2,6.2,9,'#1b1921')+oval(-3,-6,3.3,4.3,'#fff7dc')+oval(3,4,1.8,1.9,'#ffe9a9')+
      (young?line('M7 -8Q12 -8 13 -13 M7 -5Q10 -4 13 -7',2.6):line('M-10 -10Q-1 -11 9 -13',3))
    const brow = hurt?line('M-9 -22L7 -28',3):young?line('M-7 -21Q-1 -25 7 -21',2.3):shape('#332630','M-11 -17L10 -23L8 -18L-10 -14Z',1.3)
    return transform('translate('+cx+' 10) scale('+(flip?-1:1)+' 1)',base+brow)
  }
  const mouth = hurt?line('M-5 33Q1 28 6 32',2.4):young?shape('#853735','M-8 29Q1 33 9 28Q5 39 -1 38Q-6 38 -8 29Z',2)+line('M-3 35L3 35',1.5,'#ff9675'):line('M-6 33Q2 35 8 30',2.7)
  if(side) return transform('translate(-3 0)',cheek)+eyes(39)+transform('translate(45 -2) scale(.67 1)',mouth)+line('M54 15l3 4 -3 1',1.7,shadow)
  const dots = oval(14,23,1,1,'#aa5643')+oval(18,26,1.1,1.1,'#aa5643')+oval(10,26,1,1,'#aa5643')
  return both(cheek)+eyes(23)+eyes(-23,true)+line('M-1 19l2 2',1.7,shadow)+(young?both(dots):line('M36 22l4 -4m-2 7l4 -4',1.4,'#ac6246'))+mouth
}

function head(key,view,expression='open') {
  const young = key === 'man'
  const colors = palettes[key]
  const {hair,shade,high} = colors
  const side = view==='side'
  const ear = oval(53,15,11,13,skin,3)+line('M53 15q5 -7 7 -1l-4 4',2,shadow)
  const silhouette = young ? 'M-57 30Q-65 23 -64 5L-68 12Q-73 -16 -61 -44L-68 -39Q-57 -64 -34 -66Q-18 -79 3 -71Q10 -82 29 -77L21 -71Q46 -69 57 -48L66 -53L62 -40Q75 -21 65 5L69 16L60 14L58 33L45 29L36 43L-30 43L-45 33Z'
  : 'M-56 30L-62 14L-70 19L-65 -5L-79 -2L-66 -19L-74 -25L-60 -35L-72 -43L-49 -48L-54 -65L-35 -59L-28 -75L-11 -68Q-4 -81 18 -84L10 -72L37 -79L31 -68Q53 -68 65 -52L53 -51L74 -36L65 -34L75 -8L64 -12L69 12L57 8L53 22L35 42L-36 40L-36 48Z'
  let contents=shape(hair,silhouette,4)
  if(view==='back'){
    contents+=shape(shade,'M-56 9Q-30 20 -13 2L-16 17Q-3 13 6 -1L12 9L40 -4L36 9L59 -3Q55 30 24 44L23 48L7 45L1 52L-17 46L-21 49L-50 38Z',3)
    contents+=line('M-43 -44Q-27 -60 -3 -54M3 -55Q17 -54 24 -48M-46 -36L-30 -43',4,high)
    if(young) contents+=shape('#c45b31','M-63 -24Q-1 9 61 -21L63 -6Q0 21 -63 -10Z',2)+transform('translate(1 4)',starPin)
    return contents
  }
  if(side){
    contents+=shape(skin,'M-12 -23Q31 -60 56 -27L59 10L65 17L59 20Q57 40 34 46L7 47L-17 34L-22 16Z',3.6)
    contents+=shape(shadow,'M-4 -8L51 -12L56 -3L22 1L2 16L-13 32L-17 14Z',0)
    contents+=shape(hair,'M-34 -28Q5 -74 51 -52L67 -34L73 -20L54 -26L59 -10Q36 -15 24 -31Q29 -13 19 -5L16 -20L6 16L-8 8L-12 41L-26 29L-36 42L-50 14L-56 15L-60 -13Z',2.9)
    contents+=transform('translate(-58 2)',ear)
    contents+=shape(shade,'M-58 7L-40 17L-36 11L-32 17L-20 6L-21 25L-30 33L-40 25L-44 28Z',0)
    contents+=line('M-29 -43Q-8 -56 16 -49M24 -47L37 -40M-34 -35L-22 -39',4,high)
    if(young)contents+=transform('translate(11 -25)',starPin)+oval(-2,28,3,4,'#f4ad3f',1.6)
  }else{
    contents+=both(ear)
    contents+=shape(skin,'M-53 -15L-29 -46L29 -46L53 -15Q56 20 42 34Q27 48 2 51Q-21 49 -38 38Q-55 26 -53 -15Z',3.6)
    contents+=shape(shadow,'M-52 -11L-40 -18L-10 -32L37 -28L51 -13L51 8L41 -5L33 -4L25 -13L21 -3L-3 -11L-15 -2L-21 -10L-37 4L-42 -3L-47 19L-51 12Z',0)
    contents+=shape(hair,young?'M-56 18L-63 -20Q-35 -67 6 -57Q53 -52 62 -17L53 18L43 5L39 -20L35 -9Q15 -13 4 -33L8 -12L-14 -17L-13 -7L-24 -15L-39 -3L-40 -13L-47 13Z'
       :'M-60 12L-65 -30Q-39 -63 -5 -55Q40 -61 62 -31L53 12L41 -3L36 -26L28 -18L26 -31Q12 -13 -8 -6L-3 -23L-25 -7L-20 -21L-46 -4L-44 -11L-51 18Z',3)
    contents+=shape(high,young?'M-49 -39Q-25 -62 -1 -56L-8 -47L-20 -47L-22 -43L-32 -44L-40 -36Z':'M-58 -35L-36 -54L-39 -47L-14 -59L-17 -52L6 -62L-9 -46L-24 -44L-34 -38L-33 -43Z',0)
    contents+=line(young?'M12 -51Q26 -52 39 -37M31 -36l6 4M-39 -31l6 -5':'M22 -52l12 5M16 -46L27 -41M-50 -26l8 -4',3.8,high)
    if(young) contents+=transform('translate(-46 -26)',starPin)+line('M-44 -11l8 -5',2.8,'#fed360')+both(oval(55,29,3.4,4.4,'#e89632',2))
  }
  contents+=face(young,side,expression==='blink',expression==='hurt')
  if(expression==='talk'){
    contents+=transform(side?'translate(45 -2) scale(.67 1)':'translate(0 0)',oval(0,32,7,6,'#672c31',1.8)+oval(0,35,4,2,'#fa8675'))
  }
  return contents
}

function parts(key) {
  const young=key==='man'
  const {hair,high,shade,coat,light,dark,trim,accent}=palettes[key]
  const layers={}
  function part(name,box,content){layers[name]={box,content}}
  for(const view of ['front','side','back']) {
    for(const expression of view==='back'?['open']:['open','blink','hurt','talk']) {
      part('head_'+view+'_'+expression,[-84,-88,168,144],head(key,view,expression))
    }
  }
  if(young){
    part('tail',[-12,-14,68,105],shape(hair,'M-4 4Q15 -9 29 7Q43 21 39 44Q39 63 50 67L39 68L42 79Q15 78 8 62L4 70Q-9 48 8 22L-5 13Z',3.6)+shape(shade,'M11 8Q22 19 15 36Q10 57 25 66L22 59L40 72Q20 74 7 56L5 60L7 38Z',0)+line('M22 8Q36 19 32 41M34 48l2 7',4,high)+shape(trim,'M-5 0L3 -10L14 -4L13 6L18 14L8 22L-7 12Z',2.7)+line('M5 3L7 -4',3,accent))
  }
  const boots=shape('#3c3540','M-12 -3H10L11 23L8 36L-8 36L-13 19Z',3)+shape('#6c3b2c','M-12 16L11 15L11 33L19 38L18 44H-10L-14 40Z',3)+line('M-10 39L16 39M-11 23L10 21',2.2)+line('M-3 27l12 -1M-2 31l10 -1',1.8,'#e9b76e')
  part('leg',[-18,-7,42,55],boots)
  part('arm',[-18,-12,37,74],shape(coat,'M-12 3Q-5 -9 8 -4L14 11L10 30L13 37L9 43H-10L-14 33L-10 26Z',3.6)+shape(dark,'M-9 3L-4 14L-7 25L-1 34L-10 33L-12 31L-8 25Z',0)+line('M6 3l3 8M-7 29l4 5',2.5,light)+shape(young?skin:'#573225','M-6 39Q6 35 9 43L14 47L12 54L8 54Q0 61 -9 53L-10 45Z',3.1)+shape(trim,'M-13 32Q1 36 12 32L12 40Q0 44 -13 40Z',2.4)+line('M-5 49l1 5M1 50l1 5',1.6))
  const torso=shape(coat,'M-21 -9L-32 3L-28 19L-33 48L-38 58L-7 62L0 57L9 62L37 58L32 44L28 18L31 3L18 -8Z',3.4)+shape(dark,'M-28 10L-15 24L-21 48L-32 54L-25 24Z',0)+line('M1 -3L1 56M-31 49l10 -9M-17 52l6 -5',2.2)+shape('#603326','M-31 32L30 34L31 41L-32 40Z',2.2)+buckle(2,37)+line('M-24 10L-1 21L20 11M7 47L10 53L21 53',2.3,light)
  part('body_front',[-42,-16,84,84],torso+shape('#6a3825','M-21 -9L27 29L22 37L-28 -2Z',2.3)+line('M-19 2L20 32',1.2,'#ca894e')+shape('#9c5230','M13 31L35 28L38 51L17 55Z',2.8)+shape('#cd8144','M13 31L35 27L37 37L25 42L15 40Z',2)+oval(26,38,2,2,'#edc274'))
  const pack=shape('#784530','M-28 6Q-18 -2 7 2L27 8L29 40L23 53L-22 55L-30 47Z',3.6)+shape('#b66b39','M-29 9L-17 3L24 5L29 19L11 27L-12 25L-29 19Z',2.9)+shape('#633522','M-22 34H22L21 49H-22Z',2)+buckle(-12,25)+buckle(12,25)+shape(trim,'M-34 -6Q-28 -14 -9 -9H28Q36 -6 31 5L25 10L-31 7Z',3.4)+line('M-17 -9L-17 7M16 -9L14 7',4,'#643826')+line('M-10 -5L9 -5',2,accent)
  part('body_back',[-42,-16,84,84],torso+pack)
  part('body_side',[-50,-15,92,83],transform('translate(6 0) scale(.73 1)',torso)+transform('translate(-30 0) scale(.54 .93)',pack))
  part('collar',[-43,-25,86,52],shape(trim,young?'M-34 -15L-17 -16L0 -6L28 -18L37 -7L32 7L18 10L2 20L-29 8L-37 -1Z':'M-33 -19Q-2 -9 30 -19L37 -10L32 5L6 23L-28 11L-35 3Z',3)+line(scarfFolds,3,accent)+line('M-23 5Q-9 12 3 12',1.7,shade)+(young?transform('translate(13 7) scale(.64)',starPin):oval(15,4,5,5,'#e9a740',2)))
  part('ribbon',[-68,-13,76,42],shape(trim,'M0 -4Q-21 8 -51 -8L-49 2L-64 5L-49 20L-32 18L-22 23L0 6Z',3)+line('M-46 7L-27 14L-14 11',2,accent))
  part('axe',[-20,-62,62,96],shape('#9e5b35','M-5 28L-4 -53L4 -55L4 25Z',2.5)+shape('#919da1','M-11 -54Q10 -48 26 -59L35 -34Q23 -27 7 -30L7 -37L-11 -38Z',3.1)+line('M26 -53l5 16l-8 3',3,'#e0e2cb')+line('M-6 -39l11 4M-6 -34l11 4',3,'#573228'))
  part('pick',[-41,-67,88,100],shape('#a86839','M-4 28L-4 -55H4L5 29Z',2.7)+shape('#9ca2a3','M-37 -27Q-33 -55 -3 -59Q28 -56 42 -29Q19 -47 3 -43L-5 -43Q-23 -43 -37 -27Z',3.6)+line('M12 -52L25 -46',3,'#fff1cb')+shape('#925234','M-7 -54L7 -55L8 -38L-7 -37Z',2.3))
  part('spear',[-18,-103,36,150],shape('#c3854a','M-3 40L-3 -74H3L4 40Z',2.5)+shape('#b4beb8','M-11 -71L0 -100L12 -70L2 -62Z',3)+line('M1 -93V-71',2,'#fffddc')+shape(trim,'M-6 -67H8L6 -54L-6 -52Z',2.3))
  return layers
}

async function main(){
  fs.mkdirSync(directory,{recursive:true})
  for(const key of ['lin','man']){
    const fragments=parts(key)
    const dims={}
    for(const [name,layer] of Object.entries(fragments)){
      dims[name]=layer.box
      await sharp(svg(layer.content,layer.box)).png().toFile(path.join(directory,key+'_'+name+'.png'))
    }
    fs.writeFileSync(path.join(directory,key+'.json'),JSON.stringify(dims))
    const young=key==='man'
    const tails=young?both(transform('translate(58 -4) rotate(-6)',fragments.tail.content)):''
    const portrait=oval(0,0,109,109,young?'#efd183':'#8bbab1')+oval(0,0,99,99,young?'#f5bd58':'#558d89')+transform('translate(0 8)',tails+transform('translate(0 56)',fragments.body_front.content)+transform('translate(0 47)',fragments.collar.content)+fragments.head_front_open.content)
    const clipped='<defs><clipPath id="disc"><circle r="106"/></clipPath></defs><g clip-path="url(#disc)">'+portrait+'</g>'+oval(0,0,106,106,'none',5)
    await sharp(svg(clipped,[-112,-112,224,224],2)).resize(256,256).png().toFile(path.join(art,key+'.png'))
  }
}
main().catch(error=>{console.error(error);process.exitCode=1})
