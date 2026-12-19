/* jellyqda :: dev/depmap/template.js -- browser code of the code maps; maplib.template() puts it into the page */
{
const DATA=/*%%DATA%%*/null;
const S=DATA.spec,U=DATA.ui,ROOT=DATA.root;
const $=id=>document.getElementById(id);
const esc=s=>String(s==null?'':s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const url=u=>u&&u.startsWith('~/')?ROOT+u.slice(2):u;
const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
const COLS=S.cols.map(c=>c.id),CI=Object.fromEntries(S.cols.map((c,i)=>[c.id,c]));
const colr=c=>`var(--dm-c${CI[c]?CI[c].color:5})`;
const N=new Map(S.nodes.map(n=>[n.id,n]));
const slug=id=>id.replace(/[^A-Za-z0-9]+/g,'-').replace(/^-|-$/g,'');
const out=new Map(),inn=new Map();
for(const n of S.nodes){out.set(n.id,[]);inn.set(n.id,[])}
S.edges.forEach((e,i)=>{if(N.has(e[0])&&N.has(e[1])){out.get(e[0]).push(i);inn.get(e[1]).push(i)}});
const bySlug=new Map(S.nodes.map(n=>[slug(n.id),n.id]));
const gh=(n,what)=>{const r=n.repo||DATA.repo;return n.path?`${DATA.gh}${r}/${what}/main/${n.path}`:''};
const day=s=>Date.parse(s+'T00:00:00Z');
const RECENT=day(DATA.built)-30*864e5;
const isRecent=n=>n.changed&&day(n.changed)>=RECENT;
const dateFmt=s=>new Date(day(s)).toLocaleDateString(DATA.lang==='de'?'de-DE':'en-GB',{day:'numeric',month:'short',year:'numeric',timeZone:'UTC'});
const fmt=v=>typeof v==='number'?v.toLocaleString(DATA.lang==='de'?'de-DE':'en-GB'):v;

/* intro: figures, map switcher, "start here" */
$('dmFigs').innerHTML=(S.figs||[]).map(([v,l])=>`<div><strong>${esc(fmt(v))}</strong><span>${esc(l)}</span></div>`).join('');
$('dmMaps').innerHTML=`<li class="lbl">${esc(U.maps)}</li>`+DATA.maps.map(m=>`<li><a href="${esc(m.href)}"${m.me?' aria-current="page"':''}>${esc(m.t)}</a></li>`).join('')+(S.links||[]).map(([t,u])=>`<li><a href="${esc(url(u))}">${esc(t)} ↗</a></li>`).join('');
const start=(S.start||[]).filter(([id])=>N.has(id));
$('dmStart').innerHTML=start.length?`<li class="lbl">${esc(U.start)}</li>`+start.map(([id,why])=>`<li><button type="button" data-go="${esc(id)}">${esc(N.get(id).label)} <small>${esc(why)}</small></button></li>`).join(''):'';
$('dmHint').textContent=U.hint.replace('{metric}',S.metric||U.lines);

/* legend: columns, kinds of lines, "recently changed" (everything on by default, some kinds off) */
const shown=new Set(COLS);
const KINDS=Object.keys(S.kinds||{}).filter(k=>S.edges.some(e=>e[3]===k));
const kOn=new Set(KINDS.filter(k=>!S.kinds[k].hidden));
const anyRecent=S.nodes.some(isRecent);let rec=false;
const legend=$('dmLegend');
const drawLegend=()=>{
 let h=COLS.map(c=>`<li><button type="button" data-col="${esc(c)}" aria-pressed="${shown.has(c)}"><i style="background:${colr(c)}"></i>${esc(CI[c].label)}</button></li>`).join('');
 if(KINDS.length>1)h+=`<li class="sep" aria-hidden="true"></li>`+KINDS.map(k=>`<li><button type="button" data-kind="${esc(k)}" aria-pressed="${kOn.has(k)}"><svg width="22" height="8" aria-hidden="true"><line x1="0" y1="4" x2="22" y2="4" stroke="currentColor" stroke-width="2"${S.kinds[k].dash?' stroke-dasharray="2 3"':''}/></svg>${esc(S.kinds[k].name)}</button></li>`).join('');
 if(anyRecent)h+=`<li class="sep" aria-hidden="true"></li><li><button type="button" class="rec" data-rec="1" aria-pressed="${rec}"><svg width="10" height="10" aria-hidden="true"><circle cx="5" cy="5" r="4" fill="var(--dm-c7)"/></svg>${esc(U.recent)}</button></li>`;
 legend.innerHTML=h;
};
drawLegend();
legend.addEventListener('click',ev=>{const b=ev.target.closest('button');if(!b)return;let sel_;
 if(b.dataset.col){const c=b.dataset.col;if(shown.has(c)){if(shown.size>1)shown.delete(c)}else shown.add(c);sel_=`[data-col="${c}"]`}
 else if(b.dataset.kind){const k=b.dataset.kind;kOn.has(k)?kOn.delete(k):kOn.add(k);sel_=`[data-kind="${k}"]`}
 else{rec=!rec;sel_='[data-rec]'}
 drawLegend();draw();legend.querySelector(sel_).focus()});

/* layout: columns ordered by barycentre sweeps */
const order=(lists,nb,colOf)=>{
 const pos=new Map(),set=()=>lists.forEach(l=>l.forEach((id,i)=>pos.set(id,(i+.5)/l.length)));set();
 for(let it=0;it<8;it++){lists.forEach((l,ci)=>{const bc=new Map();for(const id of l){let s=0,w=0;for(const [o,ww] of nb(id)){if(colOf(o)===ci||!pos.has(o))continue;s+=pos.get(o)*ww;w+=ww}bc.set(id,w?s/w:pos.get(id))}l.sort((a,b)=>bc.get(a)-bc.get(b))});set()}
 return lists;
};
const curve=(a,b,ca,cb,bw)=>{
 if(ca===cb){const xr=a.x+bw,o=12+Math.min(22,Math.abs(a.y-b.y)*.06);return `M${xr} ${a.y}C${xr+o} ${a.y} ${xr+o} ${b.y} ${xr} ${b.y}`}
 const sx=ca<cb?a.x+bw:a.x,tx=ca<cb?b.x:b.x+bw,mx=(sx+tx)/2;return `M${sx} ${a.y}C${mx} ${a.y} ${mx} ${b.y} ${tx} ${b.y}`;
};
const fit=(t,bw)=>{const c=Math.floor((bw-16)/6.3);return t.length>c?t.slice(0,c-1)+'…':t};
const nodeSvg=(n,x,y,bw,nh,frac)=>{const c=colr(n.col);return `<g class="node${isRecent(n)?' recent':''}" data-id="${esc(n.id)}" tabindex="0" role="button" aria-label="${esc(n.label)}"${n.dim?' opacity=".7"':''}><rect class="bx" x="${x}" y="${y}" width="${bw}" height="${nh}" rx="4" style="fill:color-mix(in srgb,${c} 10%,var(--surface))"/>${frac>0?`<rect x="${x+4}" y="${y+nh-3}" width="${Math.max(2,(bw-8)*frac)}" height="2" style="fill:${c}"/>`:''}<rect x="${x}" y="${y}" width="3" height="${nh}" rx="1.5" style="fill:${c}"/><text x="${x+8}" y="${y+12.5}">${esc(fit(n.label,bw))}</text>${isRecent(n)?`<circle class="new" cx="${x+bw-6}" cy="${y+6}" r="3"/>`:''}</g>`};

const drawn=S.nodes.filter(n=>!n.off);
const colLists=order(COLS.map(c=>drawn.filter(n=>n.col===c).sort((a,b)=>b.n-a.n).map(n=>n.id)),
 id=>out.get(id).concat(inn.get(id)).map(i=>{const e=S.edges[i];return [e[0]===id?e[1]:e[0],Math.sqrt(e[2])]}),
 id=>COLS.indexOf(N.get(id).col));
const maxLen=Math.max(...colLists.map(l=>l.length));
const svg=$('dmMap'),box=$('dmFig'),wrap=$('dmWrap');
box.style.height=Math.max(420,72+maxLen*24)+'px';
const XY=new Map();let sel=null,hov=null,bwMap=0;
const mxCol={};for(const n of drawn)mxCol[n.col]=Math.max(mxCol[n.col]||0,n.n||0);
const scaleOf=c=>CI[c].own?mxCol[c]:Math.max(...COLS.filter(x=>!CI[x].own).map(x=>mxCol[x]||0));
const draw=()=>{
 const vis=COLS.filter(c=>shown.has(c));
 box.style.minWidth=Math.max(520,vis.length*178)+'px';
 const W=box.clientWidth,H=box.clientHeight;if(W<10)return;
 const pad=12,cw=(W-pad*2)/vis.length,bw=cw-36,top=58,nh=18;bwMap=bw;XY.clear();
 let nodes='',heads='';
 vis.forEach((c,vi)=>{
  const l=colLists[COLS.indexOf(c)],x=pad+vi*cw,step=Math.min(30,(H-top-10)/Math.max(1,l.length));
  heads+=`<rect x="${x}" y="14" width="${bw}" height="3" rx="1.5" style="fill:${colr(c)}"/><text class="hd" x="${x}" y="34">${esc(fit(CI[c].label,bw+20))}</text><text class="hd2" x="${x}" y="49">${esc(fit(CI[c].sub||'',bw+20))}</text>`;
  const ref=scaleOf(c)||1;
  l.forEach((id,i)=>{const n=N.get(id),y=top+i*step+(step-nh)/2;XY.set(id,{x,y:y+nh/2,c:vi});nodes+=nodeSvg(n,x,y,bw,nh,(n.n||0)/ref)});
 });
 const edges=S.edges.map((e,i)=>{if(!kOn.has(e[3])&&KINDS.length)return '';const a=XY.get(e[0]),b=XY.get(e[1]);if(!a||!b)return '';
  return `<path data-i="${i}" d="${curve(a,b,a.c,b.c,bw)}" stroke-width="${(.7+Math.log2(1+e[2])*.45).toFixed(2)}" style="stroke:${colr(N.get(e[0]).col)}"${S.kinds&&S.kinds[e[3]]&&S.kinds[e[3]].dash?' stroke-dasharray="2 3"':''}/>`}).join('');
 svg.innerHTML=`${heads}<g class="edges">${edges}</g>${nodes}`;
 svg.classList.toggle('rec',rec);
 paint();
};
const paint=()=>{
 const id=hov||sel;svg.classList.toggle('act',!!(id&&XY.has(id)));
 const on=new Set(id?[id]:[]);
 svg.querySelectorAll('.edges path').forEach(p=>{const e=S.edges[+p.dataset.i];const o=id&&(e[0]===id||e[1]===id);p.classList.toggle('on',!!o);if(o){on.add(e[0]);on.add(e[1]);p.parentNode.appendChild(p)}});
 svg.querySelectorAll('.node').forEach(g=>{g.classList.toggle('on',on.has(g.dataset.id));g.classList.toggle('sel',g.dataset.id===sel)});
 if(X.paint)X.paint(id);
};

/* panel */
const panel=$('dmPanel');
const X={};   /* hooks of extra blocks (the R package tree) */
const item=(id,w)=>{const n=N.get(id);return `<li><button type="button" data-go="${esc(id)}"><span>${esc(n?n.label:id)}</span><em>${w===''?'':esc(w)+'×'}</em></button></li>`};
const chip=it=>{const [t,u,cls,go]=it;const c=cls?` class="${esc(cls)}"`:'';
 if(go)return `<button type="button" data-go="${esc(go)}"${c}>${esc(t)}</button>`;
 if(u)return `<a href="${esc(url(u))}"${c}>${esc(t)}</a>`;return `<code${c}>${esc(t)}</code>`};
const chips=arr=>arr&&arr.length?`<div class="chips">${arr.map(chip).join('')}</div>`:`<p class="none">${esc(U.none)}</p>`;
const showPanel=id=>{
 const n=N.get(id),c=CI[n.col];
 let h=`<button type="button" id="dmClose" aria-label="${esc(U.close)}">✕</button><h2>${esc(n.label)}</h2>`;
 if(n.path&&n.path!==n.label)h+=`<p class="path">${esc(n.path)}</p>`;
 const m=[`<span class="sw" style="background:${colr(n.col)}"></span>${esc(c.label)}`];
 if(n.unit!==undefined?n.unit:n.n)m.push(`${fmt(n.n)} ${esc(n.unit||S.unit||U.lines)}`);
 if(n.changed)m.push(`${esc(U.changed)} ${esc(dateFmt(n.changed))}${isRecent(n)?' ●':''}`);
 h+=`<p class="meta">${m.join(' · ')}</p>`;
 const L=[];
 if(n.path){L.push([U.github,gh(n,n.dir?'tree':'blob')]);if(!n.dir)L.push([U.hist,gh(n,'commits')])}
 for(const l of n.links||[])L.push(l);
 if(L.length)h+=`<p class="links">${L.map(([t,u])=>`<a href="${esc(url(u))}">${esc(t)}</a>`).join('')}</p>`;
 if(n.info)h+=`<blockquote>${esc(n.info)}</blockquote>`;
 if(n.meta&&n.meta.length)h+=`<dl>${n.meta.map(([k,v])=>`<dt>${esc(k)}</dt><dd>${esc(v)}</dd>`).join('')}</dl>`;
 for(const g of n.chips||[])h+=`<h3>${esc(g.title)}${g.items.length>3?` (${g.items.length})`:''}</h3>${chips(g.items)}`;
 const o=out.get(id).map(i=>S.edges[i]),inc=inn.get(id).map(i=>S.edges[i]);
 for(const k of KINDS.length?KINDS:[undefined]){
  const K=(S.kinds||{})[k]||{},ok=o.filter(e=>e[3]===k).sort((a,b)=>b[2]-a[2]),ik=inc.filter(e=>e[3]===k).sort((a,b)=>b[2]-a[2]);
  const cnt=K.count!==false;
  if(ok.length||K.always)h+=`<h3>${esc(K.out||U.dir_out)} (${ok.length})</h3>`+(ok.length?`<ul>${ok.map(e=>item(e[1],cnt?e[2]:'')).join('')}</ul>`:`<p class="none">${esc(U.none)}</p>`);
  if(ik.length||K.always)h+=`<h3>${esc(K.in||U.dir_in)} (${ik.length})</h3>`+(ik.length?`<ul>${ik.map(e=>item(e[0],cnt?e[2]:'')).join('')}</ul>`:`<p class="none">${esc(U.none)}</p>`);
 }
 if(X.panel)h+=X.panel(id);
 panel.innerHTML=h;panel.scrollTop=0;
};
const select=(id,fromUser)=>{
 if(!N.has(id))return;sel=id;
 const n=N.get(id);if(!n.off&&!shown.has(n.col)){shown.add(n.col);drawLegend();draw()}
 if(X.select)X.select(id);
 showPanel(id);paint();
 if(fromUser){panel.classList.add('open');if(location.hash!=='#'+slug(id))history.replaceState(null,'','#'+slug(id));
  const p=XY.get(id);if(p&&wrap.scrollWidth>wrap.clientWidth&&(p.x<wrap.scrollLeft||p.x+bwMap>wrap.scrollLeft+wrap.clientWidth))wrap.scrollTo({left:p.x-wrap.clientWidth/2+bwMap/2,behavior:reduce?'auto':'smooth'})}
};
document.addEventListener('click',ev=>{const b=ev.target.closest('[data-go]');if(b&&b.closest('.dm')){select(b.dataset.go,true);return}
 if(ev.target.id==='dmClose')panel.classList.remove('open');if(!ev.target.closest('.dm-search'))hits.innerHTML=''});
X.bind=s=>{
 s.addEventListener('click',ev=>{const g=ev.target.closest('.node');if(g)select(g.dataset.id,true)});
 s.addEventListener('keydown',ev=>{if(ev.key==='Enter'||ev.key===' '){const g=ev.target.closest('.node');if(g){ev.preventDefault();select(g.dataset.id,true)}}});
 s.addEventListener('mouseover',ev=>{const g=ev.target.closest('.node');const v=g?g.dataset.id:null;if(v!==hov){hov=v;paint()}});
 s.addEventListener('mouseleave',()=>{hov=null;paint()});
};
X.bind(svg);

/* search: labels, paths and every name in node.find (functions, keys …) */
const idx=[];
for(const n of S.nodes){idx.push([n.label.toLowerCase(),n.id,n.label,n.path&&n.path!==n.label?n.path:CI[n.col].label]);
 if(n.path&&n.path!==n.label)idx.push([n.path.toLowerCase(),n.id,n.path,CI[n.col].label]);
 for(const f of n.find||[])idx.push([f.toLowerCase(),n.id,f,U.in_+' '+n.label]);}
const q=$('dmQ'),hits=$('dmHits');let cur=[];
q.addEventListener('input',()=>{const s=q.value.trim().toLowerCase();if(!s){hits.innerHTML='';cur=[];return}
 const seen=new Set();cur=idx.filter(r=>r[0].includes(s)).sort((a,b)=>(b[0].startsWith(s)-a[0].startsWith(s))||a[0].length-b[0].length).filter(r=>{const k=r[1]+'|'+r[2];if(seen.has(k))return false;seen.add(k);return true}).slice(0,10);
 hits.innerHTML=cur.length?cur.map((r,i)=>`<li><button type="button" data-k="${i}">${esc(r[2])} <small>${esc(r[3])}</small></button></li>`).join(''):`<li><button type="button" disabled>${esc(U.found_none)}</button></li>`});
q.addEventListener('keydown',ev=>{if(ev.key==='Enter'&&cur[0]){select(cur[0][1],true);hits.innerHTML=''}if(ev.key==='Escape')hits.innerHTML=''});
hits.addEventListener('click',ev=>{const b=ev.target.closest('[data-k]');if(b){const r=cur[+b.dataset.k];select(r[1],true);hits.innerHTML='';q.value=r[2]}});

/* where do I change what, how the map is made */
$('dmTasks').innerHTML=(S.tasks||[]).map(t=>`<li><b>${esc(t.q)}</b><p>${t.a}</p><div class="chips">${t.nodes.filter(id=>N.has(id)).map(id=>`<button type="button" data-go="${esc(id)}">${esc(N.get(id).label)}</button>`).join('')}</div></li>`).join('');
if(!(S.tasks||[]).length)$('dmTasksBox').hidden=true;
$('dmHow').innerHTML=(S.method||[]).map(p=>`<p>${p}</p>`).join('');
$('dmSrc').innerHTML=`<li class="lbl dm-srclbl">${esc(U.sources)}</li>`+(S.sources||[]).map(([t,p,r])=>`<li><a href="${esc(DATA.gh+(r||DATA.self)+'/blob/main/'+p)}">${esc(p)}</a><span>${esc(t)}</span></li>`).join('');
$('dmStand').innerHTML=esc(U.stand).replace('{repo}',`<a href="${esc(DATA.gh+DATA.repo)}">${esc(DATA.repo.split('/')[1])}</a>`).replace('{sha}',`<a href="${esc(DATA.gh+DATA.repo+'/commit/'+S.sha)}"><code>${esc((S.sha||'').slice(0,7))}</code></a>`).replace('{date}',esc(dateFmt(S.date||DATA.built)));

/*%%EXTRA%%*/

/* boot */
new ResizeObserver(draw).observe(box);
draw();
select(bySlug.get(location.hash.slice(1))||S.default||drawn[0].id,false);
addEventListener('hashchange',()=>{const id=bySlug.get(location.hash.slice(1));if(id&&id!==sel)select(id,true)});
}
