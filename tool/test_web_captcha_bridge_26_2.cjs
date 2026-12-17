const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const crypto = require('node:crypto').webcrypto;
const wallet = 'https://wallet.testnet.scavium.network';
const solver = 'https://captcha.wallet.testnet.scavium.network';

function sandboxHost(origin = wallet) {
  const handlers = new Map(), docHandlers = new Map();
  let iframe, posted, removed = 0, overlay, now=0, nextTimer=0;
  const timers=new Map(), focusEvents=[];
  const source = {postMessage: (data, origin) => { posted = {data, origin}; }};
  const document = {
    hidden: false,
    activeElement: null,
    hasFocus:()=>true,
    createElement(tag) {
      const element = {style:{}, children:[], isConnected:true, setAttribute(){},
        append(...nodes){ this.children.push(...nodes); },
        remove(){ removed++; focusEvents.push("remove-"+tag); },
        focus(){ document.activeElement=this; focusEvents.push("focus-"+tag); },
        addEventListener(type, cb){ this[type] = cb; }
      };
      if (tag === 'iframe') { iframe = element; element.contentWindow = source; }
      return element;
    },
    body:{append(el){ overlay = el; }},
    addEventListener:(type, cb)=>docHandlers.set(type,cb),
    removeEventListener:(type)=>docHandlers.delete(type),
  };
  const window = {
    addEventListener:(type,cb)=>handlers.set(type,cb),
    removeEventListener:(type)=>handlers.delete(type),
  };
  vm.runInNewContext(fs.readFileSync('web/captcha_bridge.js','utf8'), {
    window, document, location:{origin}, crypto, performance:{now:()=>now},
    setTimeout:(cb,ms)=>{const id=++nextTimer;timers.set(id,{cb,ms});return id;},
    clearTimeout:id=>timers.delete(id)
  });
  return {api:window.scaviumCaptcha, source,
    message:(origin, src, data)=>handlers.get('message')?.({origin,source:src,data}),
    posted:()=>posted, iframe:()=>iframe, overlay:()=>overlay,
    focus:()=>{document.activeElement=iframe;}, blur:()=>{document.hasFocus=()=>false;},
    removed:()=>removed, expire:()=>[...timers.values()].find(t=>t.ms===120000)?.cb(),
    advance:ms=>{now+=ms;}, userAction:()=>docHandlers.get("pointerdown")?.(), focusEvents, otherFocus:()=>{document.activeElement={};},
    restoreForeground:()=>{document.hasFocus=()=>true;}, hide:()=>{document.hidden=true;docHandlers.get('visibilitychange')?.();}};
}
async function hostTests() {
  let h=sandboxHost();
  let p=h.api.open('0xpublic-key');
  assert.equal(h.iframe().src,solver+'/index.html');
  assert.equal(h.api.ownsFocus(),true);
  h.otherFocus(); assert.equal(h.api.focusState(),1);
  h.focus(); assert.equal(h.api.ownsFocus(),true);
  h.blur(); assert.equal(h.api.ownsFocus(),false); assert.equal(h.api.focusState(),1);
  h.restoreForeground();
  h.message('https://evil.invalid',h.source,{type:'scavium-captcha-ready'});
  h.message(solver,{}, {type:'scavium-captcha-ready'});
  assert.equal(h.posted(),undefined);
  h.message(solver,h.source,{type:'scavium-captcha-ready'});
  const {data,origin}=h.posted();
  assert.equal(origin,solver); assert.equal(data.siteKey,'0xpublic-key');
  assert.match(data.nonce,/^[a-f0-9]{32}$/);
  h.message(solver,h.source,{type:'scavium-captcha-token',nonce:'wrong',token:'fake'});
  h.message('https://evil.invalid',h.source,{type:'scavium-captcha-token',nonce:data.nonce,token:'fake'});
  h.message(solver,{}, {type:'scavium-captcha-token',nonce:data.nonce,token:'fake'});
  assert.equal(h.removed(),0);
  h.message(solver,h.source,{type:'scavium-captcha-token',nonce:data.nonce,token:'valid-mock'});
  assert.equal(await p,'valid-mock'); assert.equal(h.removed(),1); assert.equal(h.api.ownsFocus(),false);
  assert.equal(h.api.focusState(),3);
  assert.deepEqual(h.focusEvents.slice(-2),['focus-button','remove-div']);
  h.advance(1000); assert.equal(h.api.focusState(),0);
  h=sandboxHost(); p=h.api.open('key'); h.api.cancel(); assert.equal(await p,'');
  h=sandboxHost(); p=h.api.open('key'); h.expire(); assert.equal(await p,'');
  h=sandboxHost(); p=h.api.open('key'); h.hide(); assert.equal(await p,'');
  h=sandboxHost(); assert.equal(await h.api.open('https://evil.invalid'),'');
  assert.equal(await sandboxHost('https://evil.invalid').api.open('key'),'');
  // No token while genuine foreign-window focus is lost.
  h=sandboxHost(); p=h.api.open('key'); h.message(solver,h.source,{type:'scavium-captcha-ready'});
  h.blur(); h.message(solver,h.source,{type:'scavium-captcha-token',nonce:h.posted().data.nonce,token:'mock'});
  assert.equal(await p,''); assert.equal(h.api.focusState(),0);
  // Hide cancels immediately and clears any return lease, even after settlement.
  h=sandboxHost(); p=h.api.open('key'); h.message(solver,h.source,{type:'scavium-captcha-ready'});
  h.message(solver,h.source,{type:'scavium-captcha-token',nonce:h.posted().data.nonce,token:'mock'});
  assert.equal(await p,'mock'); assert.equal(h.api.focusState(),3);
  h.hide(); assert.equal(h.api.focusState(),0);
  h=sandboxHost(); p=h.api.open('key'); h.message(solver,h.source,{type:'scavium-captcha-ready'});
  h.message(solver,h.source,{type:'scavium-captcha-token',nonce:h.posted().data.nonce,token:'mock'});
  assert.equal(await p,'mock'); assert.equal(h.api.focusState(),3);
  h.userAction(); assert.equal(h.api.focusState(),0);
  h=sandboxHost(); p=h.api.open('key'); h.api.cancel(); assert.equal(await p,''); assert.equal(h.api.focusState(),0);
  h=sandboxHost(); h.blur(); assert.equal(await h.api.open('key'),''); assert.equal(h.api.focusState(),0);
  h=sandboxHost(); p=h.api.open('key'); h.advance(120000);
  assert.equal(h.api.focusState(),0);
  h.message(solver,h.source,{type:'scavium-captcha-ready'});
  h.message(solver,h.source,{type:'scavium-captcha-token',nonce:h.posted().data.nonce,token:'mock'});
  assert.equal(await p,'');
  h=sandboxHost(); p=h.api.open('key'); h.iframe().isConnected=false;
  assert.equal(h.api.focusState(),0); h.api.cancel(); assert.equal(await p,'');
}
function childTests() {
  let receive, script, options, sent=[];
  const parent={postMessage:(data,origin)=>sent.push({data,origin})};
  const window={parent,addEventListener:(type,cb)=>receive=cb,removeEventListener(){},
    turnstile:{ready(){throw Error("ready not usable");},render:(id,opt)=>options=opt}};
  const document={getElementById:()=>({textContent:''}),createElement:()=>({}),
    head:{append:s=>script=s}};
  vm.runInNewContext(fs.readFileSync('deploy/captcha-bridge/bridge.js','utf8'),{window,document,location:{origin:solver},setTimeout:()=>1,clearTimeout(){}});
  assert.equal(sent[0].origin,wallet);
  const nonce='a'.repeat(32);
  const data={type:'scavium-captcha-start',nonce,siteKey:'key'};
  receive({origin:'https://evil.invalid',source:parent,data});
  receive({origin:wallet,source:{},data});
  assert.equal(script,undefined);
  receive({origin:wallet,source:parent,data});
  assert.equal(script.src,'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit&onload=scaviumTurnstileLoaded');
  script.onload(); assert.equal(options,undefined); window.scaviumTurnstileLoaded(); options.callback('mock-token'); options['expired-callback']();
  assert.equal(sent.length,2);
  assert.equal(sent[1].data.token,'mock-token'); assert.equal(sent[1].data.nonce,nonce);
  assert.equal(sent[1].origin,wallet);
}
hostTests().then(()=>{childTests(); console.log('PASS isolated bridge: origin, source, nonce, cancel, expiry, visibility, invalid sitekey, one-shot callback');}).catch(e=>{console.error(e);process.exitCode=1;});
