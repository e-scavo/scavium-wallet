const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync('deploy/captcha-bridge/bridge.js', 'utf8');
const wallet = 'https://wallet.testnet.scavium.network';
const solver = 'https://captcha.wallet.testnet.scavium.network';
const nonce = '1'.repeat(32);
const secretMarker = 'PRIVATE_MARKER_NOT_ALLOWED';
function fixture({origin=solver, top=false, renderUnavailable=false, renderThrows=false, appendThrows=false}={}) {
  let receiver, script, options, timer;
  let renders=0, readyCalls=0, clears=0;
  const logs=[], sent=[];
  const parent={postMessage:(data,target)=>sent.push({data,target})};
  const window={parent, addEventListener:(type,cb)=>receiver=cb, removeEventListener(){},
    turnstile:{ready(){readyCalls++; throw Error(secretMarker);},
      render(id,opt){renders++; if(renderThrows) throw Error(secretMarker); options=opt;}}};
  if(top) window.parent=window;
  if(renderUnavailable) delete window.turnstile.render;
  const document={getElementById:()=>({textContent:''}),createElement:()=>({}),
    head:{append(s){if(appendThrows) throw Error(secretMarker); script=s;}}};
  vm.runInNewContext(source,{window,document,location:{origin},
    console:{info:(...args)=>logs.push(args.join(' '))},
    setTimeout(cb,ms){assert.equal(ms,20000);timer=cb;return 7;},clearTimeout(){clears++;}});
  const message=(o=wallet,p=parent,data={type:'scavium-captcha-start',nonce,siteKey:secretMarker})=>receiver?.({origin:o,source:p,data});
  const finish=(stage,error=true)=>{
    assert.equal(sent.length,2);
    assert.equal(sent[1].target,wallet);
    assert.equal(sent[1].data.nonce,nonce);
    assert.equal(sent[1].data.type,error?'scavium-captcha-error':'scavium-captcha-token');
    assert.match(logs.at(-1),new RegExp(stage+'$'));
    assert.ok(!logs.join(' ').includes(secretMarker));
    assert.ok(!logs.join(' ').includes(nonce));
  };
  return {logs,sent,message,script:()=>script,options:()=>options,finish,
    load:()=>script?.onload(), initialize:()=>window.scaviumTurnstileLoaded(),
    callback:()=>window.scaviumTurnstileLoaded, expire:()=>timer(),
    renders:()=>renders, readyCalls:()=>readyCalls, clears:()=>clears};
}
for(const opt of [{origin:'https://evil.invalid'},{top:true}]){
  const f=fixture(opt); assert.equal(f.logs.length,0); assert.equal(f.sent.length,0);
}
{
  const f=fixture();
  f.message('https://evil.invalid'); f.message(wallet,{});
  f.message(wallet,undefined,{type:'scavium-captcha-start',nonce:'invalid',siteKey:secretMarker});
  assert.equal(f.logs.length,1); assert.equal(f.script(),undefined);
  f.message(); f.load(); f.initialize();
  f.options().callback(secretMarker);
  f.options()['error-callback'](110200); f.options()['timeout-callback']();
  f.finish('provider-token-issued',false);
  assert.equal(f.sent[1].data.token,secretMarker);
}
for (const [action,stage] of [
  [f=>f.script().onerror(), 'provider-script-load-failed'],
  [f=>{f.load(); f.initialize(); f.options()['error-callback']('110200');},'provider-error code=110200'],
  [f=>{f.load(); f.initialize(); f.options()['error-callback'](200500);},'provider-error code=200500'],
  [f=>{f.load(); f.initialize(); f.options()['error-callback'](secretMarker);},'provider-error'],
  [f=>{f.load(); f.initialize(); f.options()['error-callback']({secret:secretMarker});},'provider-error'],
  [f=>{f.load(); f.initialize(); f.options()['expired-callback']();},'provider-expired'],
  [f=>{f.load(); f.initialize(); f.options()['timeout-callback']();},'provider-timeout'],
  [f=>{f.load(); f.initialize(); f.options().callback('');},'provider-invalid-response'],
  [f=>{f.load(); f.initialize(); f.options().callback('x'.repeat(2049));},'provider-invalid-response'],
  [f=>{f.load(); f.initialize(); f.options().callback({secret:secretMarker});},'provider-invalid-response'],
]){
  const f=fixture(); f.message(); action(f); f.finish(stage);
}
for(const [opt,stage] of [[{renderUnavailable:true},'provider-render-unavailable'],[{renderThrows:true},'provider-render-failed'],[{appendThrows:true},'provider-script-append-failed']]){
  const f=fixture(opt); f.message(); f.load(); f.initialize(); f.finish(stage);
}
// DOM load does not imply provider readiness; only the named callback renders.
{
  const f=fixture(); f.message(); f.load();
  assert.equal(f.renders(),0); assert.equal(f.sent.length,1);
  const callback=f.callback(); callback(); callback(); f.initialize();
  assert.equal(f.renders(),1); assert.equal(f.readyCalls(),0);
  assert.ok(f.clears()>=1); f.expire(); assert.equal(f.sent.length,1);
  f.options().callback(secretMarker); f.finish('provider-token-issued',false);
}
// Vendor callback may precede the DOM load event.
{
  const f=fixture(); f.message(); f.initialize(); f.load();
  assert.equal(f.renders(),1); assert.equal(f.readyCalls(),0);
  f.options().callback(secretMarker); f.finish('provider-token-issued',false);
}
// Initialization timeout and late callback, fail closed exactly once.
{
  const f=fixture(); f.message(); f.load();
  const callback=f.callback(); f.expire(); callback(); f.initialize(); f.load();
  assert.equal(f.renders(),0); f.finish('provider-initialization-timeout');
}
// Load error before readiness; late callback cannot render.
{
  const f=fixture(); f.message(); const callback=f.callback();
  f.script().onerror(); callback(); f.initialize();
  assert.equal(f.renders(),0); f.finish('provider-script-load-failed');
}
console.log('PASS 26.2.2: 20 scenarios including readiness regression, both event orders, duplicate/late callback, bounded initialization, safe diagnostics');
