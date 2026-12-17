const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync('deploy/captcha-bridge/bridge.js', 'utf8');
const wallet = 'https://wallet.testnet.scavium.network';
const solver = 'https://captcha.wallet.testnet.scavium.network';
const nonce = '1'.repeat(32);
const secretMarker = 'PRIVATE_MARKER_NOT_ALLOWED';
function fixture({origin=solver, top=false, readyThrows=false, renderThrows=false, appendThrows=false}={}) {
  let receiver, script, options;
  const logs=[], sent=[];
  const parent={postMessage:(data,target)=>sent.push({data,target})};
  const window={parent, addEventListener:(type,cb)=>receiver=cb, removeEventListener(){},
    turnstile:{ready(cb){if(readyThrows) throw Error(secretMarker); cb();},
      render(id,opt){if(renderThrows) throw Error(secretMarker); options=opt;}}};
  if(top) window.parent=window;
  const document={getElementById:()=>({textContent:''}),createElement:()=>({}),
    head:{append(s){if(appendThrows) throw Error(secretMarker); script=s;}}};
  vm.runInNewContext(source,{window,document,location:{origin},
    console:{info:(...args)=>logs.push(args.join(' '))}});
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
  return {logs,sent,message,script:()=>script,options:()=>options,finish};
}
for(const opt of [{origin:'https://evil.invalid'},{top:true}]){
  const f=fixture(opt); assert.equal(f.logs.length,0); assert.equal(f.sent.length,0);
}
{
  const f=fixture();
  f.message('https://evil.invalid'); f.message(wallet,{});
  f.message(wallet,undefined,{type:'scavium-captcha-start',nonce:'invalid',siteKey:secretMarker});
  assert.equal(f.logs.length,1); assert.equal(f.script(),undefined);
  f.message(); f.script().onload();
  f.options().callback(secretMarker);
  f.options()['error-callback'](110200); f.options()['timeout-callback']();
  f.finish('provider-token-issued',false);
  assert.equal(f.sent[1].data.token,secretMarker);
}
for (const [action,stage] of [
  [f=>f.script().onerror(), 'provider-script-load-failed'],
  [f=>{f.script().onload(); f.options()['error-callback']('110200');},'provider-error code=110200'],
  [f=>{f.script().onload(); f.options()['error-callback'](200500);},'provider-error code=200500'],
  [f=>{f.script().onload(); f.options()['error-callback'](secretMarker);},'provider-error'],
  [f=>{f.script().onload(); f.options()['error-callback']({secret:secretMarker});},'provider-error'],
  [f=>{f.script().onload(); f.options()['expired-callback']();},'provider-expired'],
  [f=>{f.script().onload(); f.options()['timeout-callback']();},'provider-timeout'],
  [f=>{f.script().onload(); f.options().callback('');},'provider-invalid-response'],
  [f=>{f.script().onload(); f.options().callback('x'.repeat(2049));},'provider-invalid-response'],
  [f=>{f.script().onload(); f.options().callback({secret:secretMarker});},'provider-invalid-response'],
]){
  const f=fixture(); f.message(); action(f); f.finish(stage);
}
for(const [opt,stage] of [[{readyThrows:true},'provider-ready-failed'],[{renderThrows:true},'provider-render-failed'],[{appendThrows:true},'provider-script-append-failed']]){
  const f=fixture(opt); f.message(); f.script()?.onload(); f.finish(stage);
}
console.log('PASS 26.2.1: 16 scenarios, fixed diagnostics, redaction, fail-closed, one-shot, exact protocol');
