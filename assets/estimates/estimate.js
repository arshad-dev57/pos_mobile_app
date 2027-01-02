'use strict';
const el = id => document.getElementById(id);
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const designs = {classic:'Executive',editorial:'Editorial',letterhead:'Letterhead',minimal:'Minimal',ledger:'Ledger grid',studio:'Studio'};
const fields = {logo:'Logo',contact:'Business contact',address:'Business address',registration:'Tax registration',customer:'Customer contact and address',sku:'Item codes',reference:'Reference',notes:'Notes',terms:'Terms and conditions'};
fields.description='Item descriptions';
const pending = new Map();
let sequence = 0;
window.estimateReply = (id, result) => {
  const resolve = pending.get(id);
  if (resolve) { pending.delete(id); resolve(result); }
};
async function request(action, args = {}) {
  const result = window.estimateDesktop ? await window.estimateDesktop.call(action,args) :
    await new Promise(resolve => {
      const id=++sequence;
      pending.set(id,resolve);
      window.EstimateChannel.postMessage(JSON.stringify({id,action,args}));
    });
  if (!result.success) throw Error(result.message || 'Request failed.');
  return result.data;
}
let page='', prefs={}, current, next, logo='', working=false;
function notice(text='') { el('notice').textContent=text; el('notice').hidden=!text; }
async function run(fn) {
  if (working) return;
  working=true; notice();
  try { await fn(); } catch(e) { notice(e.message); } finally { working=false; }
}
function button(label, fn, primary=false) {
  const node=document.createElement('button');
  node.type='button'; node.textContent=label; if(primary) node.className='primary';
  node.onclick=()=>run(fn); return node;
}
function screen(key,title,actions) {
  page=key;
  document.querySelector('main').dataset.page=key;
  el('caption').textContent={list:'Open quotations and converted invoices',settings:'Choose what appears on printed quotations.',detail:'Quotation preview'}[key];
  for(const id of ['list','detail','settings']) el(id).hidden=id!==key;
  el('heading').textContent=title; el('actions').replaceChildren(...actions); window.scrollTo(0,0);
}
const format=(value,currency='') => [currency,Number(value).toLocaleString('en-US',{minimumFractionDigits:2,maximumFractionDigits:2})].filter(Boolean).join(' ');
const day = date => new Date(date.getTime()-date.getTimezoneOffset()*60000).toISOString().slice(0,10);
const listButton=()=>button('Estimates',list);
let statusFilter='all';
const isClosed=row=>row.status ? row.status==='closed' : !!row.invoiceNumber;
for(const tab of el('filters').children) tab.onclick=()=>run(async()=>{
  statusFilter=tab.dataset.status;
  await list();
});
async function list() {
  current=null;
  for(const tab of el('filters').children)tab.setAttribute('aria-pressed',String(tab.dataset.status===statusFilter));
  screen('list','Estimate register',[button('Layout settings',settings),button('Refresh',list),button('New estimate',async()=>{const row=await request('newEstimate');if(row)display(row);else await list();},true)]);
  el('rows').textContent='Loading estimates…'; el('more').hidden=true;
  try { await listPage(null); }
  catch(e) { el('rows').replaceChildren(button('Retry',list)); throw e; }
}
async function listPage(before) {
  const data=await request('list',{before,status:statusFilter});
  if(!before) el('rows').replaceChildren();
  for(const r of data.rows) {
    const b=button('',()=>openEstimate(r.id)); b.className='entry';
    const closed=isClosed(r);
    b.innerHTML='<span class="party">'+esc(r.customer)+'<span class="badge '+(closed?'closed':'open')+'">'+(closed?'Closed':'Open')+'</span></span><span class="right"><small>#'+esc(r.number)+'</small><small>'+esc(r.date)+'</small></span><span class="card-foot"><span><small>Estimate total</small>'+esc(format(r.total,r.currency))+'</span><small>'+esc(closed?(r.invoiceNumber||'Converted to invoice'):'Awaiting conversion')+'</small></span>';
    el('rows').append(b);
  }
  if(!before && !data.rows.length) el('rows').textContent=statusFilter==='all'?'No estimates yet. Tap New estimate to create one.':`No ${statusFilter} estimates.`;
  next=data.next; el('more').hidden=!next;
}
function imageUrl(url) {return /^(https:\/\/|data:image\/(png|jpeg|webp);base64,)/i.test(url||'')?url:'';}
function address(value) {return typeof value==='string'?value:Object.values(value||{}).filter(v=>typeof v==='string').join(', ');}
function documentHtml(row) {
  const d=row.document, b=d.business,c={...d.customer,name:d.billingName||d.customer.name,phone:d.billingNumber??d.customer.phone}, on=key=>prefs.show?.[key]!==false;
  const logoUrl=imageUrl(prefs.logo||b.logo), name=prefs.firm||b.name;
  const detail=[on('address')&&(prefs.address||b.address),on('contact')&&(prefs.contact||[b.phone,b.email].filter(Boolean).join(' · ')),on('registration')&&(prefs.registration||b.taxRegistrationNumber)].filter(Boolean).join('\n');
  const summary=(label,n)=>'<div><span>'+label+'</span><b>'+format(n)+'</b></div>';
  return '<article class="paper '+(Object.hasOwn(designs,prefs.design)?prefs.design:'classic')+'"><div class="brand"><div>'+(on('logo')&&logoUrl?'<img alt="Business logo" src="'+esc(logoUrl)+'">':'')+'<h2>'+esc(name)+'</h2><p>'+esc(detail)+'</p></div><div><small>Estimate</small><h2>'+esc(row.number)+'</h2></div></div><div class="bill"><div><small>Prepared for</small><h2>'+esc(c.name)+'</h2><p>'+esc(on('customer')?[c.phone,c.email,address(c.address),c.taxId].filter(Boolean).join('\n'):'')+'</p></div><div><p>Issued  '+esc(d.date)+'\nValid until  '+esc(d.validUntil)+(on('reference')&&d.reference?'\nReference  '+esc(d.reference):'')+'</p></div></div><table><thead><tr><th>Item</th><th>Qty / unit</th><th>Rate</th><th>Disc %</th><th>Tax %</th><th>Amount</th></tr></thead><tbody>'+d.items.map(l=>'<tr><td>'+esc(l.productName)+(on('sku')?'<small class="muted">'+esc(l.sku)+'</small>':'')+'</td><td>'+esc(l.quantity)+' '+esc(l.unitName)+'</td><td>'+format(l.unitPrice)+'</td><td>'+esc(l.discountPct)+'</td><td>'+esc(l.taxRate)+'</td><td>'+format(l.lineTotal)+'</td></tr>').join('')+'</tbody></table><div class="sum">'+summary('Subtotal',d.subtotal)+summary('Discount',d.discountTotal)+summary(d.inclusive?'Tax included':'Tax',d.taxTotal)+summary('Shipping',d.shipping)+'<div><strong>Total</strong><strong>'+esc(format(d.total,d.currency))+'</strong></div></div><footer>'+esc([on('notes')&&d.notes&&'Notes\n'+d.notes,on('terms')&&d.terms&&'Terms and conditions\n'+d.terms].filter(Boolean).join('\n\n'))+'</footer></article>';
}
function display(row) {
  current=row;
  const actions=[listButton(),button('Layout settings',settings),button('Print / PDF',()=>request('print',{html:el('paper').innerHTML}))];
  if (!isClosed(row)) actions.push(button('Delete estimate', async()=>{
    if (await request('delete',{id:row.id,number:row.number})) await list();
  }));
  screen('detail',row.number,actions);
  el('paper').innerHTML=documentHtml(row);el('conversion').hidden=isClosed(row);
  if(prefs.show?.description!==false) el('paper').querySelectorAll('tbody tr').forEach((tr,i)=>{
    const item=row.document.items[i];const text=item.description??item.notes;if(!text)return;
    const note=document.createElement('small');note.className='muted';note.textContent=text;tr.cells[0].append(note);
  });
  el('payment').value='';
  if(row.invoiceNumber)notice('Converted to sale invoice '+row.invoiceNumber);
}
async function openEstimate(id){display(await request('detail',{id}));}
function settings() {
  screen('settings','Estimate layout',[current?button('Back to estimate',()=>display(current)):listButton()]);
  el('designs').innerHTML=Object.entries(designs).map(([id,title])=>'<label class="choice"><input type="radio" name="design" value="'+id+'" '+((prefs.design||'classic')===id?'checked':'')+'>'+title+'</label>').join('');
  el('switches').innerHTML=Object.entries(fields).map(([id,title])=>'<label><input type="checkbox" id="show-'+id+'" '+(prefs.show?.[id]===false?'':'checked')+'>'+title+'</label>').join('');
  for(const id of ['firm','contact','address','registration','defaultTerms'])el(id).value=prefs[id]||'';
  setLogo(prefs.logo||'');
}
function setLogo(value){logo=imageUrl(value);el('logoPreview').hidden=!logo;if(logo)el('logoPreview').src=logo;}
el('more').onclick=()=>run(()=>listPage(next));
el('convert').onclick=()=>run(async()=>{
  const paymentMethod=el('payment').value;
  if(!paymentMethod)throw Error('Select the payment method before creating the invoice.');
  display(await request('convert',{id:current.id,paymentMethod}));
});
el('upload').onclick=()=>run(async()=>{const url=await request('logo');if(url)setLogo(url);});
el('removeLogo').onclick=()=>setLogo('');
el('settingsForm').onsubmit=e=>{e.preventDefault();run(async()=>{
  const updated={logo,design:document.querySelector('[name=design]:checked').value,show:{}};
  for(const key of Object.keys(fields))updated.show[key]=el('show-'+key).checked;
  for(const key of ['firm','address','contact','registration','defaultTerms'])updated[key]=el(key).value.trim();
  await request('saveSettings',updated);prefs=updated;
  if(current)display(current);
  notice('Quotation layout saved for this company.');
});};
run(async()=>{const state=await request('init');prefs=state.settings||{};if(state.settingsPage)settings();else await list();});
