const $=s=>document.querySelector(s), dialog=$('dialog'), key='gewicht.v1'
document.addEventListener('input', event => {
  const field = event.target
  if (!['weight','cm'].includes(field.id) || !field.value.includes(',')) return
  const {selectionStart, selectionEnd} = field
  field.value = field.value.replaceAll(',', '.')
  field.setSelectionRange(selectionStart, selectionEnd)
})
const paths={scale:'M8 3H16Q21 3 21 8V16Q21 21 16 21H8Q3 21 3 16V8Q3 3 8 3 M7 9Q12 5 17 9M12 12L14 8',settings:'M3 7H6M10 7H21M3 17H14M18 17H21M6 7a2 2 0 1 0 4 0a2 2 0 1 0 -4 0M14 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0',cal:'M4 5H20V21H4ZM4 10H20M8 3V7M16 3V7',plus:'M5 12H19M12 5V19',minus:'M5 12H19',home:'M3 10L12 3L21 10V20H15V14H9V20H3Z',list:'M8 6H21M8 12H21M8 18H21M3 6H4M3 12H4M3 18H4',stats:'M5 20V12M12 20V4M19 20V9',trend:'M3 17L10 10L14 14L21 6M15 6H21V12',arrow:'M10 6L16 12L10 18',avg:'M5 19L19 5M20 12A8 8 0 1 1 4 12A8 8 0 1 1 20 12',save:'M4 12L10 18L20 6'}
const icon=k=>'<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+paths[k]+'"/></svg>'
$('#logo').innerHTML=icon('scale');$('#settings').innerHTML=icon('settings')
const iso=d=>[d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-'),today=()=>iso(new Date()),date=d=>new Date(d+'T12:00:00'),ago=n=>{let d=new Date();d.setDate(d.getDate()-n);return iso(d)},fmt=(d,opt={day:'numeric',month:'long',year:'numeric'})=>date(d).toLocaleDateString('de-CH',opt),num=v=>v.toFixed(1),kg=v=>v==null?'–':num(v)+' kg',delta=v=>(v>0?'+':'')+kg(v)
let data={},tab=0,range=30,day=today(),timer,now=today()
function toast(t){$('#toast').textContent=t;clearTimeout(timer);timer=setTimeout(()=>$('#toast').textContent='',2600)}
function valid(o){return o&&typeof o==='object'&&!Array.isArray(o)&&Object.entries(o).every(([d,v])=>/^\d{4}-\d\d-\d\d$/.test(d)&&iso(date(d))===d&&d<=today()&&Number.isFinite(v)&&v>0&&v<1000&&Number.isInteger(v*10))}
function read(){let o=JSON.parse(localStorage.getItem(key)||'{}');if(!valid(o))throw Error();return o}
function write(o,msg){try{if(JSON.stringify(read())!==JSON.stringify(data)){location.reload();return}localStorage.setItem(key,JSON.stringify(o));data=o}catch{return alert('Speichern fehlgeschlagen. Prüfe den Gerätespeicher und die Browser-Einstellungen.')}dialog.close();render();toast(msg)}
const days=()=>Object.keys(data).sort(),label=d=>(d===today()?'Heute, ':'')+fmt(d,{day:'numeric',month:'long',...(d.slice(0,4)!==today().slice(0,4)?{year:'numeric'}:{})})
function monthsBack(dayKey, count) {
  const d = date(dayKey), original = d.getDate()
  d.setDate(1)
  d.setMonth(d.getMonth() - count)
  const last = new Date(d.getFullYear(), d.getMonth()+1, 0).getDate()
  d.setDate(Math.min(original, last))
  return iso(d)
}
function comparisons(compact) {
  const end = today()
  const periods = [['Heute',ago(1)],['Woche',ago(7)],['Monat',monthsBack(end,1)],
                   ['6 Monate',monthsBack(end,6)],['Jahr',monthsBack(end,12)]]
  const rows = periods.slice(0,compact ? 2 : 5).map(([name,ref]) => {
    const diff = data[end] == null || data[ref] == null ? '–' :
      delta(Math.round((data[end]-data[ref])*10)/10)
    return '<div><div>'+name+(compact?'':'<small>Vergleich mit '+fmt(ref)+'</small>')+
      '</div><strong>'+diff+'</strong></div>'
  }).join('')
  return compact ? '<section class="changes short">'+rows+'</section>' :
    '<section class="changes"><h2>Veränderung</h2>'+rows+
    '<p>Ein Strich bedeutet, dass heute oder am Vergleichstag eine Messung fehlt.</p></section>'
}
function render(){
let all=days(),ds=all.filter(d=>!range||d>=ago(range-1)),values=ds.map(d=>data[d]),n=ds.length
$('#title').textContent=['Mein Gewicht','Einträge','Statistik'][tab]
$('nav').innerHTML=['Übersicht','Einträge','Statistik'].map((t,i)=>'<button class="'+(tab===i?'active':'')+'" onclick="go('+i+')">'+icon(['home','list','stats'][i])+t+'</button>').join('')
let previous=all.filter(d=>d<day).at(-1), suggested=!data[day] && previous && day===today()
let hero='<section id="hero"><label class="date">'+icon('cal')+label(day)+'<input type="date" aria-label="Datum wählen" value="'+day+'" max="'+today()+'" onchange="if(this.value && this.value<=today()){day=this.value;render()}"></label><p>'+(data[day]?'Gespeichert':suggested?'Vorschlag vom '+fmt(previous):'Gewicht eintragen')+'</p><form><div class="measure"><button type="button" aria-label="100 Gramm weniger" onclick="step(-1)">'+icon('minus')+'</button><input id="weight" aria-label="Gewicht in Kilogramm" inputmode="decimal" placeholder="–.–" maxlength="5" onfocus="this.select()" value="'+(data[day]?num(data[day]):suggested?num(data[previous]):'')+'"><b>kg</b><button type="button" aria-label="100 Gramm mehr" onclick="step(1)">'+icon('plus')+'</button></div><button class="primary">'+icon('save')+(data[day]?'Änderung speichern':'Gewicht speichern')+'</button></form></section>'
let graph='<section><div class="row"><h2>Gewichtsverlauf</h2><span class="tag">'+(!all.length?'Beispiel':n===1?'1 Messung':n+' Messungen')+'</span></div><div class="tabs">'+[7,30,90,0].map(r=>'<button class="'+(range===r?'active':'')+'" onclick="period('+r+')">'+(r?r+' Tage':'Alle')+'</button>').join('')+'</div>'+chart(ds,!all.length)+'<div class="muted" id="hint">'+(!all.length?'Nach dem ersten Eintrag siehst du hier deine Werte.':n?fmt(ds[0])+(n>1?' – '+fmt(ds.at(-1)):' · '+kg(values[0])):'Keine Messungen in diesem Zeitraum.')+'</div></section>'
let metrics='<div class="metrics">'+[['avg','Durchschnitt',n?kg(Math.round(values.reduce((a,b)=>a+Math.round(b*10),0)/n)/10):'–'],['trend','Messungen',String(n)],['minus','Tiefstwert',n?kg(Math.min(...values)):'–'],['plus','Höchstwert',n?kg(Math.max(...values)):'–']].map(([ic,t,v])=>'<section><small>'+icon(ic)+t+'</small><strong>'+v+'</strong></section>').join('')+'</div>'
let list='<section class="list"><h2>'+(tab?'Alle Messungen':'Letzte Einträge')+'</h2>'+(all.length?all.reverse().slice(0,tab?Infinity:3).map(d=>'<button class="item" onclick="edit(\''+d+'\')"><span>'+label(d)+'<small>'+fmt(d,{weekday:'long'})+'</small></span>'+kg(data[d])+icon('arrow')+'</button>').join(''):'<p>Noch keine Einträge vorhanden.</p>')+'</section>'
$('#content').innerHTML=tab===1?'<button class="primary" onclick="go(0)">'+icon('plus')+'Gewicht eintragen</button>'+list:tab===2?'<div class="grid"><div>'+comparisons(false)+bmiCard()+'</div><div>'+graph+metrics+'</div></div>':'<div class="grid"><div>'+hero+comparisons(true)+(all.length?list:'')+'</div><div>'+bmiCard()+graph+'</div></div>'
if(!tab) $('#weight').oninput=()=>$('#hero p').textContent='Gewicht eintragen'
if(!tab)$('form').onsubmit=e=>{e.preventDefault();save(day)}
}
function go(i){tab=i;day=today();render();scrollTo(0,0)}
function period(r){let draft=$('#weight')?.value;range=r;render();if($('#weight'))$('#weight').value=draft}
function step(s){let w=$('#weight'),v=Number(w.value.replace(',','.'))||data[days().filter(d=>d<=day).at(-1)];if(!v)return w.focus();w.value=num(Math.max(.1,Math.min(999.9,v+s/10)));w.oninput()}
function save(d){let raw=$('#weight').value.trim(),v=Number(raw.replace(',','.'));if(!/^\d{1,3}([.,]\d)?$/.test(raw)||v<=0)return alert('Gib dein Gewicht mit maximal einer Nachkommastelle ein, z. B. 72.5.');write({...data,[d]:v},'Gewicht gespeichert')}
function chart(ds,demo){
if(!ds.length&&!demo)return ''
let vals=demo?[73.2,73,73.1,72.8,72.9,72.6,72.5,72.7,72.4,72.3,72.5,72.2,72.1,72.3,72]:ds.map(d=>data[d])
if(demo){if(range===7)vals=vals.slice(-7);ds=vals.map((_,i)=>ago(Math.round((range||60)-1-i*((range||60)-1)/(vals.length-1))))}
let lo=Math.min(...vals),hi=Math.max(...vals),mid=(hi+lo)/2,span=Math.max(.3,Math.ceil((hi-lo)*6)/10),times=ds.map(Date.parse),pts=vals.map((v,i)=>[ds.length===1?175:36+273*(times[i]-times[0])/(times.at(-1)-times[0]),77-60*(v-mid)/span])
let line='M'+pts.join(' L')
return '<svg class="chart" viewBox="0 0 320 166" role="img" aria-label="'+(demo?'Beispielverlauf':'Gewichtsverlauf in Kilogramm')+'"><defs><linearGradient id="fill" x2="0" y2="1"><stop stop-color="#9674ff" stop-opacity=".36"/><stop offset="1" stop-color="#9674ff" stop-opacity=".02"/></linearGradient></defs>'+[0,1,2,3].map(i=>'<path d="M36 '+(17+i*40)+'h273" stroke="#e6e5ef" stroke-dasharray="3 4"/><text y="'+(21+i*40)+'" font-size="11" fill="#76748b">'+num(mid+span-i*span*2/3)+'</text>').join('')+'<path fill="url(#fill)" d="'+line+'V137H'+pts[0][0]+'Z"/><path fill="none" stroke="#7550da" stroke-width="2.6" d="'+line+'"/>'+pts.map(([x,y],i)=>'<circle cx="'+x+'" cy="'+y+'" r="'+(i===pts.length-1?5:pts.length>35?0:3)+'" fill="'+(i===pts.length-1?'#7042df':'white')+'" stroke="#7650d6" stroke-width="1.7"/>').join('')+(ds.length===1?[.5]:times.at(-1)-times[0]<259200000?[0,1]:[0,1/3,2/3,1]).map(f=>'<text x="'+(36+273*f)+'" y="159" text-anchor="'+(f===1?'end':'middle')+'" fill="#76748b" font-size="11">'+new Date(times[0]+(times.at(-1)-times[0])*f).toLocaleDateString('de-CH',{day:'2-digit',month:'2-digit',timeZone:'UTC'})+'</text>').join('')+(demo?'':pts.map(([x,y],i)=>'<circle cx="'+x+'" cy="'+y+'" r="10" fill="transparent" onclick="inspectDay(\''+ds[i]+'\')"/>').join(''))+'</svg>'
}
function inspectDay(d){$('#hint').textContent=fmt(d)+' · '+kg(data[d])}
function modal(body){dialog.innerHTML=body+'<button onclick="dialog.close()">Schliessen</button>';dialog.showModal()}
function edit(d){modal('<h2>'+fmt(d)+'</h2><p>'+kg(data[d])+'</p><button class="primary" id="change">Bearbeiten</button><button class="danger" id="remove">Eintrag löschen</button>');$('#change').onclick=()=>{dialog.close();go(0);day=d;render();$('#weight').focus()};$('#remove').onclick=()=>{if(confirm('Eintrag vom '+fmt(d)+' löschen?')){let o={...data};delete o[d];write(o,'Eintrag gelöscht')}}}
$('#settings').onclick=()=>modal('<h2>Einstellungen</h2><button class="soft" onclick="dialog.close();bmiSetup()">BMI-Profil</button><p><b>Gewichtsdaten und Sicherung</b></p><p>Deine Messungen bleiben lokal in dieser App. Beim Löschen der Websitedaten oder einem Gerätewechsel können sie verloren gehen. Sichere sie regelmässig. Die Sicherungsdatei ist unverschlüsselt.</p><button class="primary" onclick="backup()">Sicherung herunterladen</button><label class="soft">Sicherung einlesen<input hidden type="file" accept=".json,application/json" onchange="restore(this.files[0])"></label>')
function backup(){let a=document.createElement('a');a.href=URL.createObjectURL(new Blob([JSON.stringify(data)],{type:'application/json'}));a.download='Gewicht-'+today()+'.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),60000)}
async function restore(file){if(!file)return;try{let o=JSON.parse(await file.text());if(!valid(o)||!Object.keys(o).length)throw Error();if(confirm(Object.keys(o).length+' Messungen einlesen? Bei gleichem Datum wird der bisherige Wert ersetzt.'))write({...data,...o},'Sicherung eingelesen')}catch{alert('Keine gültige Gewichtssicherung mit Messungen.')}}
const profileKey='GewichTig.bmi.v1'
function profile(){
  try {
    const p=JSON.parse(localStorage.getItem(profileKey))
    if(p && Number.isFinite(p.cm) && p.cm>=50 && p.cm<=275 &&
      (p.group==='adult'||(p.group==='young'&&['1','2'].includes(p.sex)&&typeof p.birth==='string'&&/^\d{4}-\d\d-\d\d$/.test(p.birth)&&iso(date(p.birth))===p.birth)))return p
  }catch{}
}
function monthsAt(b,d){
  let a=date(b),z=date(d)
  return (z.getFullYear()-a.getFullYear())*12+z.getMonth()-a.getMonth()-(z.getDate()<a.getDate()?1:0)
}
function bmiSetup(){
  const p=profile()
  modal(`<h2>Mein BMI-Profil</h2><p>Die App nutzt dein zuletzt gespeichertes Gewicht. Gib die Körpergrösse zum Zeitpunkt dieser Messung an.</p>
  <form id="profileForm">
  <label>Körpergrösse in cm<input id="cm" required inputmode="decimal" placeholder="z. B. 175.5" value="${p?String(p.cm):''}"></label>
  <label>Alter am Messtag<select required id="group"><option value="">Bitte wählen</option><option value="adult">Ab 20 Jahren</option><option value="young">2 bis 19 Jahre</option></select></label>
  <div id="youth"><label>Geburtsdatum<input type="date" id="birth" max="${today()}" value="${p?.group==='young'?p.birth:''}"></label>
  <label>Geschlecht für die Referenzkurve<select id="sex"><option value="">Bitte wählen</option><option value="2">Weiblich</option><option value="1">Männlich</option></select></label></div>
  <p>Nur lokal gespeichert. Die Gewichtssicherung enthält keine Profilangaben. Während einer Schwangerschaft oder bei einer Essstörung bitte keinen BMI-Vergleich verwenden.</p>
  <p id="err" role="alert"></p><button class="primary">Profil speichern</button></form>
  ${p?'<button id="forget" class="danger">BMI-Profil löschen</button>':''}`)
  const group=$('#group'),birth=$('#birth'),sex=$('#sex')
  group.value=p?.group||''
  sex.value=p?.sex||''
  group.onchange=()=>{birth.disabled=sex.disabled=$('#youth').hidden=group.value!=='young';birth.required=sex.required=!birth.disabled}
  group.onchange()
  function update(next){
    try{if(next)localStorage.setItem(profileKey,JSON.stringify(next));else localStorage.removeItem(profileKey)}
    catch{return $('#err').textContent='Lokaler Speicher nicht verfügbar.'}
    dialog.close();period(range);toast(next?'Profil gespeichert':'BMI-Profil gelöscht')
  }
  if(p)$('#forget').onclick=()=>{if(confirm('BMI-Profil löschen? Deine Gewichtseinträge bleiben erhalten.'))update(null)}
  $('#profileForm').onsubmit=e=>{
    e.preventDefault()
    const raw=$('#cm').value.trim(),cm=Number(raw.replace(',','.')),next={cm,group:group.value}
    if(!/^\d{2,3}([.,]\d)?$/.test(raw)||cm<50||cm>275)return $('#err').textContent='Gib 50 bis 275 cm mit höchstens einer Nachkommastelle ein.'
    if(next.group==='young'){
      const m=monthsAt(birth.value,days().at(-1)||today())
      if(!(m>=24&&m<240))return $('#err').textContent='Prüfe das Geburtsdatum. Am letzten Messtag muss das Alter zwischen 2 und 19 Jahren liegen.'
      Object.assign(next,{birth:birth.value,sex:sex.value})
    }
    update(next)
  }
}
function weightGoal(cm,weight){
  // Integer millimetres and tenths of a kg keep the upper bound exclusive.
  const square=Math.round(cm*10)**2
  const min=Math.ceil(185*square/1000000)
  const max=Math.ceil(250*square/1000000)-1
  const current=Math.round(weight*10)
  const target=Math.max(min,Math.min(max,current))
  const range=num(min/10)+'–'+kg(max/10)
  const inside=current===target
  return `<div class="goal"><div class="row"><b>Gewichtsziel</b><span>${inside?'Im Zielbereich':kg(target/10)}</span></div>
    <p>${inside?'Dein Gewicht liegt im grünen Bereich.':'Nächster Wert im grünen Bereich.'}</p>
    <div class="row"><span>Zielbereich</span><b>${range}</b></div></div>`
}
function bmiCard(){
  const p=profile(),d=days().at(-1)
  const card=body=>`<section class="bmi"><div class="row"><h2>Aktueller BMI</h2><button onclick="bmiSetup()">${p?'Profil ändern':'Einrichten'}${icon('arrow')}</button></div>${body}</section>`
  if(!p)return card('<p>Ergänze deine Körpergrösse und Altersgruppe für den Vergleich mit dem Referenzbereich.</p>')
  if(!d)return card('<p>Speichere dein erstes Gewicht, um deinen BMI zu sehen.</p>')
  const m=p.group==='young'?monthsAt(p.birth,d):240,young=m<240
  if(m<24)return card('<p>Für diese Messung ist kein Vergleich ab 2 Jahren möglich. Prüfe das Datum und dein Profil.</p>')
  const [lo,hi]=young?bmiCurves[p.sex][m-24]:[18.5,25]
  const value=Number((data[d]*10000/(p.cm*p.cm)).toFixed(10))
  const status=value<lo?'Unter dem Bereich':value>=hi?'Über dem Bereich':'Im Bereich'
  const left=Math.min(lo-5,Math.max(0,value-2)),right=Math.max(hi+5,value+2)
  const x=n=>100*(n-left)/(right-left)
  const shown=n=>n.toLocaleString('de-CH',{minimumFractionDigits:1,maximumFractionDigits:young?2:1})
  const score=value<lo&&+value.toFixed(young?2:1)>=+lo.toFixed(young?2:1)?'&lt; '+shown(lo):
    value<hi&&+value.toFixed(young?2:1)>=+hi.toFixed(young?2:1)?'&lt; '+shown(hi):shown(value)
  return card(`<div class="row"><strong>${score}</strong><span class="tag">${status}</span></div>
    <p>${fmt(d)} · ${kg(data[d])} · ${String(p.cm)} cm</p>
    <div class="track" aria-hidden="true"><i style="left:${x(lo)}%;width:${x(hi)-x(lo)}%"></i><b style="left:${x(value)}%"></b></div>
    <div class="ref">Referenzbereich <b>${young?'ca. ':''}${shown(lo)} bis unter ${shown(hi)}</b></div>
    ${young?'':weightGoal(p.cm,data[d])}
    <details><summary>Wie wird der BMI eingeordnet?</summary><p>Gewicht in kg geteilt durch die Körpergrösse in Metern zum Quadrat. Für die Einordnung zählen die ungerundeten Werte.</p>
    <p>${young?'Mit '+Math.floor(m/12)+' Jahren und '+m%12+' Monaten gilt die '+(p.sex==='1'?'männliche':'weibliche')+' CDC-Kurve vom 5. bis unter das 85. Perzentil. Aktualisiere die Grösse bei Wachstum. Besprich Fragen mit der Kinderarztpraxis.':'Ab 20 Jahren gilt der allgemeine CDC-Bereich. Das Gewichtsziel zeigt den nächstgelegenen Wert innerhalb dieses Bereichs in 100-Gramm-Schritten. Es dient nur als Orientierung.'} Der BMI ist eine Orientierung, kein persönlicher Idealwert und keine Diagnose.</p>
    <a href="https://www.cdc.gov/bmi/${young?'child-teen-calculator':'adult-calculator'}/bmi-categories.html" target="_blank" rel="noreferrer">Quelle (CDC)</a></details>`)
}

// CDC BMI-for-age, monthly P5 and P85, ages 24–239 months. https://www.cdc.gov/growthcharts/data/zscore/bmiagerev.csv
const bmiCurves={"1":[[14.71929257,18.11954923],[14.68360841,18.03668013],[14.64843329,17.95700228],[14.61378626,17.88047101],[14.57968578,17.80704259],[14.54614966,17.73667414],[14.51319492,17.66932346],[14.48083795,17.6049486],[14.44909329,17.54350898],[14.41797561,17.48496295],[14.38749811,17.42926933],[14.35767293,17.37638677],[14.32851119,17.32627356],[14.30002256,17.27888795],[14.27221761,17.23418554],[14.24510202,17.19212545],[14.21868433,17.15266201],[14.19297011,17.11575098],[14.16796472,17.08134677],[14.14367089,17.04940504],[14.12009269,17.0198786],[14.09723246,16.99272087],[14.07508966,16.96788739],[14.05366443,16.94533215],[14.03295533,16.92501028],[14.01295984,16.90687779],[13.99367445,16.89089179],[13.97509464,16.87701073],[13.95721572,16.86519374],[13.94002947,16.85540483],[13.92353116,16.8476049],[13.90771281,16.84175987],[13.89256678,16.8378366],[13.87808525,16.83580365],[13.86425959,16.83563223],[13.85108308,16.83729272],[13.83854804,16.84075838],[13.82664746,16.84600319],[13.81537489,16.85300198],[13.8047237,16.86173124],[13.79469004,16.87216519],[13.78526882,16.88428085],[13.77645627,16.89805459],[13.76824936,16.91346275],[13.76064574,16.93048153],[13.75364373,16.94908693],[13.7472423,16.96925461],[13.74144099,16.99095993],[13.73623987,17.01417786],[13.73163946,17.03888299],[13.72764072,17.06504953],[13.72424433,17.09265223],[13.72145289,17.12166319],[13.71926775,17.15205629],[13.71769094,17.18380454],[13.71672458,17.21688072],[13.71637124,17.25125697],[13.71663233,17.28690708],[13.71751078,17.32380254],[13.71900887,17.3619157],[13.72112886,17.40121891],[13.72387293,17.44168456],[13.72724315,17.48328513],[13.7312415,17.52599317],[13.73586983,17.56978138],[13.7411299,17.61462266],[13.74702309,17.66048985],[13.753551,17.70735632],[13.7607148,17.75519541],[13.76851558,17.80398077],[13.77695423,17.85368626],[13.78603145,17.90428602],[13.79574779,17.95575444],[13.80610355,18.00806622],[13.81709878,18.06119653],[13.82873375,18.1151201],[13.84100784,18.16981303],[13.85392068,18.22525119],[13.86747174,18.28141055],[13.88166013,18.33826774],[13.89648454,18.39579999],[13.91194439,18.45398355],[13.92803786,18.51279647],[13.94476358,18.57221621],[13.9621189,18.63222223],[13.98010297,18.69279128],[13.99871328,18.75390266],[14.01794738,18.81553565],[14.03780282,18.87766958],[14.0582769,18.94028419],[14.07936677,19.00335954],[14.10106937,19.06687603],[14.1233815,19.13081436],[14.14629977,19.19515554],[14.16982063,19.25988094],[14.19394037,19.3249722],[14.21865508,19.3904113],[14.24396081,19.45618042],[14.26985313,19.52226247],[14.29632789,19.58864006],[14.32338048,19.65529649],[14.35100623,19.72221531],[14.37920031,19.78938034],[14.40795771,19.85677572],[14.43727329,19.92438591],[14.46714175,19.99219565],[14.49755765,20.06019002],[14.52851537,20.12835437],[14.56000917,20.19667437],[14.59203313,20.265136],[14.62458122,20.33372554],[14.65764722,20.40242956],[14.69122381,20.4712365],[14.72530601,20.54013114],[14.75988661,20.60910189],[14.79495883,20.6781365],[14.83051578,20.74722303],[14.86655039,20.81634983],[14.90305549,20.88550554],[14.94002374,20.95467909],[14.97744768,21.02385969],[15.01531973,21.09303687],[15.05363215,21.1622004],[15.09237707,21.23134038],[15.13154651,21.30044717],[15.17113234,21.36951141],[15.2111263,21.43852405],[15.25152001,21.5074763],[15.29230496,21.57635964],[15.33347251,21.64516586],[15.37501389,21.71388701],[15.41692023,21.78251541],[15.4591825,21.85104367],[15.50179159,21.91946467],[15.54473823,21.98777156],[15.58801305,22.05595776],[15.63160658,22.12401698],[15.67550919,22.19194317],[15.71971118,22.25973057],[15.7642027,22.32737368],[15.80897382,22.39486727],[15.85401448,22.46220636],[15.89931451,22.52938625],[15.94486363,22.5964025],[15.99065148,22.66325092],[16.03666757,22.7299276],[16.0829013,22.79642886],[16.129342,22.86275131],[16.17597888,22.92889179],[16.22280106,22.99484741],[16.26979755,23.06061552],[16.31695728,23.12619375],[16.3642691,23.19157996],[16.41172173,23.25677226],[16.45930384,23.32176902],[16.50700399,23.38656886],[16.55481067,23.45117065],[16.60271228,23.5155735],[16.65069714,23.57977678],[16.69875348,23.6437801],[16.74686947,23.70758332],[16.79503318,23.77118654],[16.84323264,23.83459013],[16.89145577,23.89779468],[16.93969043,23.96080104],[16.98792443,24.02361032],[17.03614547,24.08622386],[17.08434122,24.14864327],[17.13249925,24.21087038],[17.18060709,24.2729073],[17.22865219,24.33475639],[17.27662259,24.39641931],[17.32450423,24.4579009],[17.37228509,24.51920324],[17.41995236,24.58032971],[17.46749315,24.64128395],[17.51489451,24.70206989],[17.56214342,24.76269168],[17.60922679,24.82315378],[17.65613146,24.88346091],[17.70284417,24.94361805],[17.74935161,25.00363048],[17.79564039,25.06350375],[17.84169701,25.1232437],[17.8875079,25.18285645],[17.9330594,25.24234842],[17.97833773,25.30172632],[18.02332903,25.36099716],[18.06801933,25.42016826],[18.11239453,25.47924723],[18.15644042,25.538242],[18.20014256,25.59716095],[18.24348662,25.65601244],[18.28645727,25.71480629],[18.32904183,25.77354888],[18.37122369,25.83225207],[18.41298696,25.89092687],[18.45431794,25.94958116],[18.49520062,26.00822631],[18.53561932,26.06687321],[18.57555819,26.1255331],[18.61500111,26.18421759],[18.65393178,26.24293861],[18.69233437,26.30170723],[18.73019025,26.36053932],[18.7674838,26.41944523],[18.80419732,26.47843912],[18.84031318,26.53753478],[18.87581348,26.59674639],[18.91067999,26.65608851],[18.9448942,26.71557609],[18.97843726,26.77522448],[19.0112887,26.83505132],[19.04343134,26.89506944],[19.07484425,26.95529697],[19.10550722,27.01575092]],"2":[[14.3801866,17.97371413],[14.34527262,17.88748812],[14.31096806,17.80489051],[14.27727686,17.72586396],[14.24420303,17.65035137],[14.21174909,17.57829774],[14.17991775,17.50964839],[14.14871111,17.44434994],[14.11813062,17.38235043],[14.08817793,17.32359846],[14.0588539,17.26804436],[14.03015932,17.21563951],[14.00209476,17.16633643],[13.97466073,17.12008872],[13.94785767,17.07685104],[13.92168608,17.03657894],[13.89614655,16.99922885],[13.87123981,16.96475788],[13.84696678,16.93312378],[13.82332865,16.90428477],[13.80032682,16.87819947],[13.77796299,16.85482681],[13.75623885,16.83412628],[13.73515717,16.81605638],[13.71472021,16.80057671],[13.6949307,16.78764654],[13.67579162,16.77722512],[13.65730608,16.76927159],[13.63947739,16.76374505],[13.62230894,16.76060449],[13.60580421,16.75980884],[13.58996673,16.76131695],[13.57480002,16.76508763],[13.56030761,16.77107966],[13.54649295,16.77925184],[13.53335941,16.78956298],[13.52091027,16.80197195],[13.50914853,16.81643792],[13.4980774,16.83291965],[13.48769977,16.85137625],[13.47801782,16.87176785],[13.4690344,16.89405345],[13.46075175,16.91819285],[13.45317191,16.94414613],[13.44629667,16.97187362],[13.44012761,17.00133593],[13.43466608,17.03249399],[13.42991321,17.065309],[13.42587042,17.09974172],[13.42253788,17.13575468],[13.41991629,17.17330968],[13.41800595,17.21236911],[13.41680692,17.25289572],[13.41631905,17.29485256],[13.41654198,17.33820304],[13.41747514,17.38291092],[13.41911775,17.42894029],[13.42146884,17.4762556],[13.42452722,17.52482162],[13.42829152,17.57460349],[13.43276016,17.6255667],[13.43793139,17.67767708],[13.44380325,17.7309008],[13.45037362,17.78520438],[13.45764018,17.8405547],[13.46560044,17.89691898],[13.47425174,17.95426475],[13.48359125,18.01255992],[13.49361598,18.07177271],[13.50432278,18.13187166],[13.51570835,18.19282565],[13.52776922,18.25460388],[13.54050176,18.31717594],[13.55390172,18.38051241],[13.56796556,18.44458291],[13.58268918,18.50935798],[13.59806788,18.57480931],[13.61409768,18.6409074],[13.63077388,18.70762408],[13.6480912,18.77493214],[13.6660455,18.84280276],[13.68463148,18.91120897],[13.70384401,18.98012366],[13.72367745,19.04952063],[13.74412656,19.11937316],[13.7651862,19.18965453],[13.78684956,19.26034062],[13.80911155,19.33140487],[13.83196589,19.4028226],[13.85540667,19.47456869],[13.87942647,19.54662051],[13.90402053,19.6189515],[13.92918106,19.69153965],[13.95490163,19.7643612],[13.98117536,19.83739314],[14.00799522,19.91061278],[14.03535405,19.98399779],[14.06324456,20.05752615],[14.0916593,20.13117619],[14.12059071,20.20492657],[14.15003106,20.27875629],[14.17997251,20.35264468],[14.21040706,20.42657139],[14.2413266,20.50051644],[14.27272286,20.57446015],[14.30458743,20.64838321],[14.33691178,20.72226661],[14.36968723,20.79609169],[14.40290497,20.86984014],[14.43655605,20.94349396],[14.47063181,21.01703489],[14.50512237,21.09044653],[14.54001862,21.16371155],[14.57531107,21.2368133],[14.61099007,21.30973548],[14.64704584,21.38246211],[14.68346846,21.45497756],[14.72024789,21.52726655],[14.75737391,21.5993141],[14.7948362,21.6711056],[14.83262428,21.74262677],[14.87072753,21.81386368],[14.90913518,21.88480271],[14.94783635,21.95543061],[14.98681999,22.02573445],[15.0260749,22.09570166],[15.06558978,22.16531999],[15.10535314,22.23457754],[15.14535337,22.30346276],[15.18557871,22.37196443],[15.22601726,22.44007167],[15.26665697,22.50777397],[15.30748565,22.57506113],[15.34849095,22.6419233],[15.38966039,22.70835101],[15.43098133,22.77433508],[15.47244099,22.83986672],[15.51402643,22.90493747],[15.55572457,22.96953922],[15.59752218,23.03366421],[15.63940588,23.09730502],[15.68136213,23.16045458],[15.72337724,23.2231062],[15.76543738,23.28525349],[15.80752854,23.34689045],[15.84963659,23.40801143],[15.89174721,23.46861112],[15.93384595,23.52868458],[15.97591819,23.5882272],[16.01794916,23.64723476],[16.05992392,23.70570337],[16.10182739,23.76362952],[16.14364432,23.82101004],[16.1853593,23.87784214],[16.22695676,23.93412338],[16.26842096,23.98985168],[16.30973602,24.04502533],[16.35088587,24.09964299],[16.3918543,24.15370368],[16.43262492,24.20720678],[16.47318119,24.26015204],[16.5135064,24.3125396],[16.55358366,24.36436993],[16.59339594,24.41564391],[16.63292602,24.46636278],[16.67215653,24.51652812],[16.71106993,24.56614194],[16.74964852,24.61520657],[16.78787442,24.66372475],[16.82572959,24.71169957],[16.86319583,24.75913451],[16.90025476,24.80603342],[16.93688787,24.85240053],[16.97307644,24.89824041],[17.00880162,24.94355805],[17.04404492,24.98835785],[17.07878553,25.03264836],[17.11300574,25.07643282],[17.14668547,25.11971866],[17.17980508,25.16251271],[17.21234472,25.20482218],[17.24428517,25.24665348],[17.27560407,25.28801794],[17.30628297,25.32892108],[17.33630159,25.3693713],[17.36563825,25.40937929],[17.39427286,25.44895346],[17.42218439,25.48810377],[17.44935184,25.52684029],[17.47575509,25.56517184],[17.50136974,25.603114],[17.52617667,25.64067435],[17.55015468,25.67786376],[17.57328018,25.714697],[17.59553468,25.75118107],[17.61689275,25.7873338],[17.63733356,25.82316611],[17.6568349,25.85869115],[17.67537444,25.89392241],[17.69292976,25.92887369],[17.70947829,25.96355908],[17.72499741,25.99799301],[17.73946435,26.03219019],[17.75285625,26.06616563],[17.76515018,26.09993465],[17.77632308,26.13351285],[17.78635182,26.16691611],[17.79521318,26.20016061],[17.80288385,26.23326279],[17.80934044,26.26623937],[17.81455755,26.29911039],[17.81851675,26.33188509],[17.82119134,26.36458581],[17.82255737,26.39723077],[17.8225906,26.42983873],[17.82126653,26.4624291]]}
try{data=read();render()}catch{alert('Lokale Daten konnten nicht geladen werden. Bitte prüfe die Browser-Einstellungen.')}
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&today()!==now){now=today();if(day!==now&&tab===0)go(0);else render()}})
