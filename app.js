const API = "https://colorbyredserver.netlify.app/.netlify/functions";
const $ = (selector) => document.querySelector(selector);
const limit = 4 * 1024 * 1024;
const audio = new Audio("./assets/color.mp3");
let pictures = [], chosenFile = null, puzzle = null, selected = 0, undo = [], autoNext = true, hint = -1, zoom = 1, celebrated = false;

function status(element, text, error = false) { element.textContent = text; element.classList.toggle("error", error); }
function toast(text) { const el = $("#toast"); el.textContent = text; el.classList.add("show"); setTimeout(() => el.classList.remove("show"), 2300); }
async function jsonRequest(url, options) {
  let response;
  try { response = await fetch(url, options); }
  catch { throw new Error("Couldn’t connect to the shared gallery. The Netlify server may need its latest update deployed."); }
  let result = {}; try { result = await response.json(); } catch {}
  if (!response.ok) throw new Error(result.error || `Request failed (${response.status}).`);
  return result;
}

async function loadGallery() {
  const grid = $("#gallery-grid"); grid.innerHTML = '<div class="loading-card"><span class="spinner"></span><p>Gathering the pixels…</p></div>'; $("#empty-state").hidden = true;
  try { const result = await jsonRequest(`${API}/gallery`, { cache: "no-store" }); pictures = Array.isArray(result) ? result : []; drawGallery(); }
  catch (error) { grid.replaceChildren(); const card = document.createElement("div"); card.className = "loading-card"; card.textContent = error.message || "The gallery is unavailable."; grid.append(card); $("#picture-count").textContent = "0"; }
}
function drawGallery() {
  const grid = $("#gallery-grid"), query = $("#search").value.trim().toLocaleLowerCase();
  const shown = pictures.filter((item) => String(item.title || "").toLocaleLowerCase().includes(query));
  grid.replaceChildren(); $("#picture-count").textContent = String(shown.length); $("#empty-state").hidden = shown.length > 0;
  if (!shown.length) { $("#empty-state h3").textContent = query ? "No pictures match that search" : "No pictures yet"; $("#empty-state p").textContent = query ? "Try another name or clear your search." : "Upload the first PNG and start the community wall."; }
  for (const item of shown) {
    const card = document.createElement("article"); card.className = "picture-card";
    const wrap = document.createElement("div"); wrap.className = "picture-image";
    const image = document.createElement("img"); image.src = `${API}/image?id=${encodeURIComponent(item.id)}`; image.alt = String(item.title || "Community picture"); image.loading = "lazy"; wrap.append(image);
    const meta = document.createElement("div"); meta.className = "picture-meta";
    const title = document.createElement("h3"); title.textContent = String(item.title || "Untitled");
    const date = document.createElement("time"); date.textContent = item.createdAt ? new Intl.DateTimeFormat(undefined, { month: "short", day: "numeric" }).format(new Date(item.createdAt)) : "Community art"; meta.append(title, date);
    const button = document.createElement("button"); button.className = "color-button"; button.innerHTML = "<span>Color this</span><span aria-hidden='true'>↗</span>"; button.addEventListener("click", () => colorCommunity(item, button));
    card.append(wrap, meta, button); grid.append(card);
  }
}

function preview(file, target, label) {
  const url = URL.createObjectURL(file), image = document.createElement("img"); image.src = url; image.alt = "Selected picture preview"; image.onload = () => URL.revokeObjectURL(url); target.replaceChildren(image); if (label) label.textContent = file.name;
}
function readyToMake() { $("#make-puzzle").disabled = !chosenFile || !$("#local-title").value.trim(); }
$("#local-file").addEventListener("change", () => { chosenFile = $("#local-file").files?.[0] || null; if (chosenFile) preview(chosenFile, $("#local-preview"), $("#local-file-name")); readyToMake(); });
$("#local-title").addEventListener("input", readyToMake);
$("#detail-slider").addEventListener("input", (event) => { $("#detail-value").value = event.target.value; $("#detail-value").textContent = event.target.value; });

$("#make-puzzle").addEventListener("click", async () => {
  if (!chosenFile) return status($("#create-message"), "Choose a picture first.", true);
  const title = $("#local-title").value.trim(); if (!title) return status($("#create-message"), "Name your pixels before making the puzzle.", true);
  const button = $("#make-puzzle"); button.disabled = true; button.textContent = "Making your puzzle…";
  try { status($("#create-message"), "Preparing your pixels…"); startGame(await convert(chosenFile, title, Number($("#detail-slider").value), `local-${crypto.randomUUID()}`)); }
  catch (error) { status($("#create-message"), error.message || "Couldn’t open that picture.", true); }
  finally { button.textContent = "Make my puzzle ↗"; readyToMake(); }
});

function uploadReady() { $("#upload-button").disabled = !$("#share-file").files?.length || !$("#share-title").value.trim() || !$("#public-consent").checked; }
$("#share-file").addEventListener("change", () => {
  const file = $("#share-file").files?.[0]; if (!file) return;
  if (file.type !== "image/png" || !file.name.toLowerCase().endsWith(".png")) { status($("#upload-message"), "Choose a PNG to share to the gallery.", true); $("#share-file").value = ""; return; }
  if (file.size > limit) { status($("#upload-message"), "That PNG is over 4 MB. Choose a smaller picture.", true); $("#share-file").value = ""; return; }
  preview(file, $("#share-preview")); status($("#upload-message"), "PNG ready to share."); uploadReady();
});
$("#share-title").addEventListener("input", uploadReady); $("#public-consent").addEventListener("change", uploadReady);
$("#upload-form").addEventListener("submit", async (event) => {
  event.preventDefault(); const file = $("#share-file").files?.[0], title = $("#share-title").value.trim();
  if (!file) return status($("#upload-message"), "Choose a PNG first.", true);
  if (!title) return status($("#upload-message"), "Name your pixels before uploading.", true);
  if (!$("#public-consent").checked) return status($("#upload-message"), "Confirm public sharing permission to continue.", true);
  const button = $("#upload-button"); button.disabled = true; button.textContent = "Sharing your picture…";
  try { const body = new FormData(); body.set("title", title); body.set("file", file, file.name); await jsonRequest(`${API}/upload`, { method: "POST", body }); status($("#upload-message"), "Your picture is on the community wall!"); $("#upload-form").reset(); $("#share-preview").innerHTML = '<div class="preview-placeholder"><span class="mini-pixels">▦</span><span>Your picture<br>will appear here</span></div>'; uploadReady(); await loadGallery(); }
  catch (error) { status($("#upload-message"), error.message || "Couldn’t upload. Try again.", true); }
  finally { button.innerHTML = "Upload to the gallery <span aria-hidden='true'>↗</span>"; uploadReady(); }
});

async function bitmap(blob) {
  if (window.createImageBitmap) { try { return await createImageBitmap(blob); } catch {} }
  return new Promise((resolve, reject) => { const img = new Image(), url = URL.createObjectURL(blob); img.onload = () => { URL.revokeObjectURL(url); resolve(img); }; img.onerror = () => { URL.revokeObjectURL(url); reject(new Error("This picture format isn’t supported on this device.")); }; img.src = url; });
}
function distance(a, b) { const r = a[0]-b[0], g = a[1]-b[1], bl = a[2]-b[2]; return .2126*r*r + .7152*g*g + .0722*bl*bl; }
async function convert(blob, title, detail, id) {
  const image = await bitmap(blob), aspect = image.width / image.height;
  const width = image.width >= image.height ? detail : Math.max(1, Math.floor(detail * aspect));
  const height = image.height > image.width ? detail : Math.max(1, Math.floor(detail / aspect));
  const canvas = document.createElement("canvas"); canvas.width = width; canvas.height = height;
  const c = canvas.getContext("2d", { willReadFrequently: true }); c.fillStyle = "white"; c.fillRect(0, 0, width, height); c.imageSmoothingEnabled = true; c.drawImage(image, 0, 0, width, height); image.close?.();
  const rgba = c.getImageData(0, 0, width, height).data, n = width * height, samples = [];
  for (let i = 0, step = Math.max(1, Math.floor(n / 1800)); i < n; i += step) { const p = i * 4; samples.push([rgba[p], rgba[p+1], rgba[p+2]]); }
  const k = Math.min(12, samples.length); let centers = Array.from({ length: k }, (_, i) => [...samples[Math.floor(i * samples.length / k)]]);
  for (let pass = 0; pass < 5; pass++) { const sums = Array.from({ length: k }, () => [0,0,0,0]); for (const pix of samples) { let ix=0, best=Infinity; for (let j=0;j<k;j++){const d=distance(pix,centers[j]);if(d<best){best=d;ix=j;}} sums[ix][0]+=pix[0];sums[ix][1]+=pix[1];sums[ix][2]+=pix[2];sums[ix][3]++; } centers=centers.map((old,i)=>sums[i][3]?sums[i].slice(0,3).map(v=>v/sums[i][3]):old); }
  const labels = new Uint8Array(n); for (let i=0;i<n;i++){const p=i*4,pix=[rgba[p],rgba[p+1],rgba[p+2]];let ix=0,best=Infinity;for(let j=0;j<k;j++){const d=distance(pix,centers[j]);if(d<best){best=d;ix=j;}}labels[i]=ix;}
  const regions = new Int32Array(n).fill(-1), cells = new Array(n), queue = new Int32Array(n); let rid=0;
  for(let start=0;start<n;start++){if(regions[start]!==-1)continue;const color=labels[start];let h=0,t=0;queue[t++]=start;regions[start]=rid;while(h<t){const ix=queue[h++],x=ix%width,y=Math.floor(ix/width);cells[ix]={x,y,color,region:rid};const neighbors=[x?ix-1:-1,x+1<width?ix+1:-1,y?ix-width:-1,y+1<height?ix+width:-1];for(const j of neighbors)if(j>=0&&regions[j]===-1&&labels[j]===color){regions[j]=rid;queue[t++]=j;}}rid++;}
  const palette = centers.map((rgb,id)=>({id,rgb:rgb.map(v=>Math.max(0,Math.min(255,Math.round(v))))}));
  const result={id,title:title.trim(),width,height,cells,palette,completed:new Set()}; try { result.completed=new Set(JSON.parse(localStorage.getItem(`color-by-red-progress:${id}`)||"[]")); } catch {} return result;
}

async function colorCommunity(item, button) {
  const label = button.innerHTML; button.disabled = true; button.textContent = "Preparing…";
  try { const response=await fetch(`${API}/image?id=${encodeURIComponent(item.id)}`,{mode:"cors",cache:"no-store"}); if(!response.ok)throw new Error("Couldn’t download that community picture."); startGame(await convert(await response.blob(),item.title,Number($("#detail-slider").value),`community-${item.id}`)); }
  catch(error){toast(error.message||"Couldn’t prepare that picture.");} finally {button.disabled=false;button.innerHTML=label;}
}
function startGame(value) {
  puzzle=value; undo=[]; hint=-1; zoom=1; celebrated=false;
  selected=puzzle.palette.find(c=>puzzle.cells.some(cell=>cell.color===c.id&&!puzzle.completed.has(cell.region)))?.id??0;
  $("#home").hidden=true; $("#game").hidden=false; document.body.classList.add("playing"); $("#game-title").textContent=puzzle.title; window.scrollTo(0,0); render();
}
function remaining(color){return puzzle.cells.filter(c=>c.color===color&&!puzzle.completed.has(c.region)).length;}
function render(){if(!puzzle)return;const cellSize=18,canvas=$("#board"),ctx=canvas.getContext("2d");canvas.width=puzzle.width*cellSize;canvas.height=puzzle.height*cellSize;canvas.style.transform=`scale(${zoom})`;ctx.fillStyle="white";ctx.fillRect(0,0,canvas.width,canvas.height);
  for(const cell of puzzle.cells){const x=cell.x*cellSize,y=cell.y*cellSize;if(puzzle.completed.has(cell.region)){ctx.fillStyle=`rgb(${puzzle.palette[cell.color].rgb.join(" ")})`;ctx.fillRect(x,y,cellSize,cellSize);}else{if(cell.color===selected){ctx.fillStyle=`rgba(225,55,54,.26)`;ctx.fillRect(x+1,y+1,cellSize-2,cellSize-2);}else if(cell.region===hint){ctx.fillStyle="rgba(245,188,65,.68)";ctx.fillRect(x+1,y+1,cellSize-2,cellSize-2);}ctx.strokeStyle="rgba(25,23,21,.34)";ctx.lineWidth=.8;ctx.strokeRect(x+.4,y+.4,cellSize-.8,cellSize-.8);ctx.fillStyle="#171615";ctx.font="700 10px ui-monospace,monospace";ctx.textAlign="center";ctx.textBaseline="middle";ctx.fillText(String(cell.color+1),x+cellSize/2,y+cellSize/2);}}
  const regions=new Set(puzzle.cells.map(c=>c.region)),percent=regions.size?Math.round(puzzle.completed.size/regions.size*100):100;$("#progress-text").textContent=`${percent}%`;$("#progress-fill").style.width=`${percent}%`;localStorage.setItem(`color-by-red-progress:${puzzle.id}`,JSON.stringify([...puzzle.completed]));drawPalette();if(percent===100&&!celebrated)celebrate();
}
function drawPalette(){const el=$("#palette");el.replaceChildren();for(const color of puzzle.palette){const count=remaining(color.id),button=document.createElement("button");button.className=`palette-item${selected===color.id?" active":""}`;button.disabled=!count;button.setAttribute("aria-label",`Color ${color.id+1}, ${count} spaces left`);button.innerHTML=`<span class="palette-swatch" style="background:rgb(${color.rgb.join(" ")})">${color.id+1}</span><b>${color.id+1}</b><small>${count}</small>`;button.onclick=()=>{selected=color.id;hint=-1;$("#selected-label").textContent=`Color ${selected+1}`;render();};el.append(button);}$("#selected-label").textContent=`Color ${selected+1}`;}
function cellAtPointer(canvas,event){
  const rect=canvas.getBoundingClientRect(),style=getComputedStyle(canvas),scaleX=rect.width/canvas.offsetWidth,scaleY=rect.height/canvas.offsetHeight;
  const left=rect.left+(parseFloat(style.borderLeftWidth)||0)*scaleX,top=rect.top+(parseFloat(style.borderTopWidth)||0)*scaleY;
  const width=canvas.clientWidth*scaleX,height=canvas.clientHeight*scaleY,fit=Math.min(width/canvas.width,height/canvas.height);
  const drawnWidth=canvas.width*fit,drawnHeight=canvas.height*fit,drawLeft=left+(width-drawnWidth)/2,drawTop=top+(height-drawnHeight)/2;
  const x=Math.floor((event.clientX-drawLeft)/drawnWidth*puzzle.width),y=Math.floor((event.clientY-drawTop)/drawnHeight*puzzle.height);
  return x>=0&&y>=0&&x<puzzle.width&&y<puzzle.height?puzzle.cells[y*puzzle.width+x]:null;
}
function paintAtPointer(event){
  if(!puzzle||(event.pointerType==="mouse"&&event.button!==0))return;
  const cell=cellAtPointer(event.currentTarget,event);if(!cell)return;
  if(puzzle.completed.has(cell.region))return;
  if(cell.color!==selected){$("#game-message").textContent=`That square needs color ${cell.color+1}.`;return;}
  try{audio.currentTime=0;audio.play().catch(()=>{});}catch{}
  undo.push(new Set(puzzle.completed));puzzle.completed.add(cell.region);hint=-1;$("#game-message").textContent="Nice! That area is filled.";render();
  if(autoNext&&!remaining(selected)){const next=puzzle.palette.find(c=>remaining(c.id)>0);if(next)selected=next.id;render();}
}
$("#board").addEventListener("pointerup",paintAtPointer);
$("#board").addEventListener("click",paintAtPointer);
$("#undo-button").onclick=()=>{const previous=undo.pop();if(!previous)return toast("Nothing to undo yet.");puzzle.completed=previous;celebrated=false;render();};
$("#hint-button").onclick=()=>{const cell=puzzle?.cells.find(c=>c.color===selected&&!puzzle.completed.has(c.region));if(!cell)return toast("That color is all done!");hint=cell.region;render();setTimeout(()=>{hint=-1;render();},1500);};
$("#auto-button").onclick=event=>{autoNext=!autoNext;event.currentTarget.classList.toggle("selected",autoNext);event.currentTarget.textContent=autoNext?"Auto next ✓":"Auto next";};
$("#zoom-in").onclick=()=>{zoom=Math.min(1.6,zoom+.15);render();};$("#zoom-out").onclick=()=>{zoom=Math.max(.7,zoom-.15);render();};
function celebrate(){celebrated=true;const layer=$("#celebration");layer.replaceChildren();for(let i=0;i<65;i++){const bit=document.createElement("i");bit.className="confetti-bit";bit.style.setProperty("--left",`${Math.random()*100}%`);bit.style.setProperty("--delay",`${Math.random()*2}s`);bit.style.setProperty("--duration",`${2.5+Math.random()*3}s`);bit.style.setProperty("--color",["#df3e39","#f3b452","#71916a","#8472a8","#ef9562"][i%5]);layer.append(bit);}const card=document.createElement("div");card.className="celebration-card";card.innerHTML="<span class='party-icon'>✦</span><h2>Pixel party!</h2><p>Picture complete!</p>";const button=document.createElement("button");button.className="button button-dark";button.textContent="Awesome!";button.onclick=()=>layer.hidden=true;card.append(button);layer.append(card);layer.hidden=false;}
$("#back-button").onclick=()=>{$("#game").hidden=true;$("#home").hidden=false;document.body.classList.remove("playing");window.scrollTo(0,0);};
$("#celebration-done").onclick=()=>$("#celebration").hidden=true;
$("#export-button").onclick=()=>{const out=document.createElement("canvas"),size=32;out.width=puzzle.width*size;out.height=puzzle.height*size;const c=out.getContext("2d");for(const cell of puzzle.cells)if(puzzle.completed.has(cell.region)){c.fillStyle=`rgb(${puzzle.palette[cell.color].rgb.join(" ")})`;c.fillRect(cell.x*size,cell.y*size,size,size);}out.toBlob(async blob=>{if(!blob)return toast("Couldn’t export the PNG.");const name=`${puzzle.title.replace(/[^\p{L}\p{N}]+/gu,"-").replace(/^-|-$/g,"")||"color-by-red"}.png`,file=new File([blob],name,{type:"image/png"});try{if(navigator.canShare?.({files:[file]})&&navigator.share)await navigator.share({files:[file],title:puzzle.title});else{const a=document.createElement("a"),url=URL.createObjectURL(blob);a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),1500);}}catch(error){if(error.name!=="AbortError")toast("Couldn’t share the PNG.");}},"image/png");};
$("#back-button").addEventListener("keydown",event=>{if(event.key==="Escape")$("#back-button").click();});
$("#search").addEventListener("input",drawGallery);$("#refresh-button").addEventListener("click",loadGallery);
document.querySelectorAll("[data-scroll]").forEach(button=>button.addEventListener("click",()=>document.getElementById(button.dataset.scroll).scrollIntoView({behavior:"smooth"})));
loadGallery();
