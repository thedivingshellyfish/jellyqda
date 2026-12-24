/* R package map only (inserted into template.html by map_rpkg.py): the
   packages in one compact row and the tree of which package brings which.
   Uses N, S, X, esc, colr, nodeSvg, order, curve, fit, select from the template. */
{
const E=S.extra,T=E.t,TP=E.pk||{},HAS=Object.keys(TP).length>0;
const box=$('dmExtra');
const imp=S.nodes.filter(n=>n.col==='pakete'&&!n.off).sort((a,b)=>(b.n||0)-(a.n||0)),mx=imp[0]?Math.max(1,imp[0].n):1;
box.innerHTML=`<details class="dm-sec" id="dmPkgs"><summary>${esc(T.h)}</summary><p class="sub">${esc(T.sub)}</p>
<div class="dm-pk">${imp.map(n=>`<button type="button" data-go="${esc(n.id)}" class="${n.dim?'dim':''}" style="--w:${Math.max(3,100*(n.n||0)/mx).toFixed(1)}%">${esc(n.label)} <em>${fmt(n.n||0)}</em></button>`).join('')}</div>
<p class="none">${esc(T.legend)}</p>
<h3 class="th">${esc(T.tree_h)}</h3><p class="sub">${esc(T.tree_sub)}</p>
${HAS?`<div class="dm-scroll"><div class="dm-fig" id="dmTreeFig" style="min-width:880px"><svg id="dmTree" role="group" aria-label="${esc(T.tree_aria)}"></svg></div></div>`:`<p class="none">${esc(T.tree_none)}</p>`}</details>`;
if(HAS){
 const down=new Map(),up=new Map(),TD=new Map();
 for(const p in TP){down.set(p,TP[p].d);up.set(p,[])}
 for(const p in TP)for(const d of TP[p].d)up.get(d).push(p);
 let q=[...E.direct];q.forEach(p=>TD.set(p,0));
 while(q.length){const p=q.shift();for(const d of down.get(p))if(!TD.has(d)){TD.set(d,TD.get(p)+1);q.push(d)}}
 const reach=(starts,skip)=>{const s=new Set(),q=starts.filter(p=>p!==skip);q.forEach(p=>s.add(p));while(q.length){const p=q.pop();for(const d of down.get(p)||[])if(d!==skip&&!s.has(d)){s.add(d);q.push(d)}}return s};
 const closure=p=>{const s=reach([p]);s.delete(p);return s};
 const ancestors=p=>{const s=new Set(),q=[p];while(q.length){const x=q.pop();for(const u of up.get(x)||[])if(!s.has(u)){s.add(u);q.push(u)}}return s};
 const onlyBecause=p=>{const c=closure(p),rest=reach(E.direct,p);return [...c].filter(x=>!rest.has(x)).sort()};
 const all=Object.keys(TP),maxD=Math.max(...TD.values());
 const lists=order([...Array(maxD+1)].map((_,d)=>all.filter(p=>TD.get(p)===d).sort()),p=>down.get(p).concat(up.get(p)).map(o=>[o,1]),p=>TD.get(p));
 const tEdges=[];for(const p of all)for(const d of down.get(p))tEdges.push([p,d]);
 const tsvg=$('dmTree'),tbox=$('dmTreeFig');
 tbox.style.height=(72+Math.max(...lists.map(l=>l.length))*24)+'px';
 const TXY=new Map(),nC=p=>closure(p).size,mxC=Math.max(1,...all.map(nC));
 const drawTree=()=>{const W=tbox.clientWidth,H=tbox.clientHeight;if(W<10)return;
  const pad=12,cw=(W-pad*2)/lists.length,bw=Math.min(190,cw-48),top=58,nh=18;TXY.clear();let nodes='',heads='';
  lists.forEach((l,ci)=>{const x=pad+ci*cw,step=Math.min(30,(H-top-10)/l.length),col=ci===0?'pakete':'fundament';
   heads+=`<rect x="${x}" y="14" width="${bw}" height="3" rx="1.5" style="fill:${colr(col)}"/><text class="hd" x="${x}" y="34">${esc(T.cols[ci]||T.step+' '+(ci+1))}</text><text class="hd2" x="${x}" y="49">${l.length}</text>`;
   l.forEach((p,i)=>{const y=top+i*step+(step-nh)/2;TXY.set(p,{x,y:y+nh/2,c:ci});nodes+=nodeSvg({id:'pkg:'+p,label:p,col},x,y,bw,nh,nC(p)/mxC)})});
  const edges=tEdges.map(([a,b],i)=>{const A=TXY.get(a),B=TXY.get(b);return `<path data-t="${i}" d="${curve(A,B,A.c,B.c,bw)}" stroke-width="1" style="stroke:${colr(A.c===0?'pakete':'fundament')}"/>`}).join('');
  tsvg.innerHTML=`${heads}<g class="edges">${edges}</g>${nodes}`;paintTree(sel)};
 const paintTree=id=>{const p=id&&id.startsWith('pkg:')?id.slice(4):null,act=p&&TP[p];tsvg.classList.toggle('act',!!act);if(!act)return;
  const dn=reach([p]),an=ancestors(p),on=new Set([...dn,...an]);
  tsvg.querySelectorAll('.edges path').forEach(el=>{const [a,b]=tEdges[+el.dataset.t];const d=dn.has(a)&&dn.has(b),u=(an.has(a)||a===p)&&(an.has(b)||b===p);el.classList.toggle('on',d||u);el.style.strokeDasharray=u&&!d?'4 3':'';if(d||u)el.parentNode.appendChild(el)});
  tsvg.querySelectorAll('.node').forEach(g=>{const x=g.dataset.id.slice(4);g.classList.toggle('on',on.has(x));g.classList.toggle('sel',x===p)})};
 const pch=arr=>arr.length?`<div class="chips">${arr.map(p=>`<button type="button" data-go="pkg:${esc(p)}">${esc(p)}</button>`).join('')}</div>`:`<p class="none">${esc(U.none)}</p>`;
 X.paint=paintTree;
 X.panel=id=>{if(!id.startsWith('pkg:'))return '';const p=id.slice(4);if(!TP[p])return '';
  const c=[...closure(p)].sort(),only=onlyBecause(p),via=E.direct.filter(d=>d===p||closure(d).has(p));
  let h=`<h3>${esc(T.brings.replace('{n}',c.length))}</h3>${pch(c)}<h3>${esc(T.only.replace('{n}',only.length))}</h3>${pch(only)}`;
  h+=`<h3>${esc(T.needed_by)}</h3>${pch([...up.get(p)].sort())}`+(E.direct.includes(p)?`<p class="none">${esc(T.direct)}</p>`:`<h3>${esc(T.via)}</h3>${pch(via)}`);
  return h};
 X.select=id=>{if(N.get(id)&&N.get(id).off)$('dmPkgs').open=true};
 X.bind(tsvg);
 new ResizeObserver(drawTree).observe(tbox);
 $('dmPkgs').addEventListener('toggle',drawTree);
}
}
