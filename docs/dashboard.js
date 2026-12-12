'use strict';
const byId=id=>document.getElementById(id);
let reports=[];
const filters=['country','network','host','date','stage','source'];
function cell(row,value,className){
  const td=document.createElement('td');
  td.textContent=value==null||value===''?'—':String(value);
  if(className)td.className=className;
  row.appendChild(td); return td;
}
function safeEvidence(value){
  try{
    const u=new URL(value);
    if(u.protocol==='https:'&&(u.hostname==='explorer.ooni.org'||(u.hostname==='github.com'&&u.pathname.startsWith('/Mustafaiq1998x/Network-Reachability-Toolkit/'))))return u.href;
  }catch{}
  return null;
}
function addOptions(id,items){
  [...new Set(items.filter(Boolean))].sort().forEach(x=>{const option=document.createElement('option');option.value=x;option.textContent=x;byId(id).appendChild(option);});
}
function networkName(r){return [r.isp,r.asn].filter(Boolean).join(' / ')||'Not supplied';}
function stageLabel(stage){return String(stage||'UNKNOWN').replaceAll('_',' ').toLowerCase();}
function matchesReport(r){
  return (!byId('country').value||r.country===byId('country').value)
    && networkName(r).toLowerCase().includes(byId('network').value.trim().toLowerCase())
    && (!byId('date').value||String(r.date_utc)>=byId('date').value)
    && (!byId('source').value||r.source===byId('source').value);
}
function render(){
  const base=reports.filter(matchesReport);
  const items=[];
  for(const r of base)for(const t of Array.isArray(r.targets)?r.targets:[]){
    if(!String(t.host||'').toLowerCase().includes(byId('host').value.trim().toLowerCase()))continue;
    if(byId('stage').value&&t.stage!==byId('stage').value)continue;
    items.push({r,t});
  }
  items.sort((a,b)=>String(b.r.date_utc).localeCompare(String(a.r.date_utc)));
  const tbody=byId('results');tbody.replaceChildren();
  for(const {r,t} of items){
    const tr=document.createElement('tr');
    cell(tr,r.date_utc);cell(tr,r.country);cell(tr,networkName(r));cell(tr,t.host);cell(tr,t.dns);cell(tr,t.tcp);cell(tr,t.tls);cell(tr,t.http);
    cell(tr,stageLabel(t.stage),t.stage==='HTTP_RESPONSE'?'stage-response':'stage-fail');
    const td=cell(tr,r.source);const url=safeEvidence(r.evidence_url);
    if(url){const a=document.createElement('a');a.href=url;a.textContent=' Evidence';a.rel='noopener noreferrer';td.appendChild(document.createElement('br'));td.appendChild(a);}
    tbody.appendChild(tr);
  }
  const shown=new Set(items.map(x=>x.r));
  byId('report-count').textContent=String(shown.size);
  byId('row-count').textContent=String(items.length);
  byId('failure-count').textContent=String(items.filter(x=>x.t.http==='000').length);
  byId('country-count').textContent=String(new Set(items.map(x=>x.r.country).filter(Boolean)).size);
  byId('status').textContent=items.length+' matching host observation(s). Counts are not estimates of prevalence.';
  const dnsBody=byId('dns-results');dnsBody.replaceChildren();let n=0;
  for(const r of base)for(const d of Array.isArray(r.public_dns)?r.public_dns:[]){
    const tr=document.createElement('tr');cell(tr,r.date_utc);cell(tr,r.country);cell(tr,networkName(r));cell(tr,d.resolver);cell(tr,d.udp53);cell(tr,d.tcp53);cell(tr,d.doh_endpoint);dnsBody.appendChild(tr);n++;
  }
  byId('dns-status').textContent=n?n+' resolver observation(s).':'No public DNS observations in this dataset/filter.';
}
async function load(){
  try{
    const response=await fetch('data/reports.json',{cache:'no-cache'});
    if(!response.ok)throw new Error('HTTP '+response.status);
    const data=await response.json();
    if(data.schema!=='nrt-dashboard-v1'||!Array.isArray(data.reports))throw new Error('Invalid dataset');
    reports=data.reports;
    addOptions('country',reports.map(r=>r.country));addOptions('source',reports.map(r=>r.source));
    filters.forEach(id=>byId(id).addEventListener('input',render));render();
  }catch(e){byId('status').textContent='Dataset unavailable. Use the hosted GitHub Pages site after it is enabled, or open the JSON dataset directly.';}
}
load();
