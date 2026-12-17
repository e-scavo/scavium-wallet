const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const bootstrap = fs.readFileSync('web/flutter_bootstrap.js', 'utf8')
  .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');
const id = 'a'.repeat(64);
let called = false;
const build = {mainJsPath:'main.dart.js'};
vm.runInNewContext(bootstrap, {
  URL, document:{currentScript:{src:'https://wallet.testnet.scavium.network/flutter_bootstrap.js?release=' + id}},
  _flutter:{buildConfig:{builds:[build]}, loader:{load(...args){assert.equal(args.length,0);called=true;}}}
});
assert.equal(build.mainJsPath, 'main.dart.js?release=' + id);
assert.ok(called);
const handlers = {};
let unregistered = 0, skipped = 0;
const self = {addEventListener(name, callback){handlers[name]=callback;},
  skipWaiting(){skipped++;return Promise.resolve();},
  registration:{unregister(){unregistered++;return Promise.resolve(true);}}};
vm.runInNewContext(fs.readFileSync('deploy/wallet-web/retire_flutter_service_worker.js','utf8'),{self});
for(const event of ['install','activate']) handlers[event]({waitUntil(p){assert.equal(typeof p.then,'function');}});
assert.equal(skipped,1);assert.equal(unregistered,1);
console.log('PASS: versioned main entrypoint, no worker registration or storage calls, legacy retirement');
