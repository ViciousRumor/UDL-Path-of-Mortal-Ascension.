const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync('editions/exchange.js','utf8'),ctx);
const codec=vm.runInContext('UDLExchange',ctx);
for(const kind of ['UDL1','UDLR1','UDLH1','UDLD1'])test(kind+' legacy round trip',()=>{const payload=kind==='UDLD1'?[{record:{character:'Mortal é & %'}}]:{character:'Mortal é & %',favor:10};const legacy=kind+':'+encodeURIComponent(JSON.stringify(payload));assert.equal(codec.encode(kind,payload),legacy);assert.equal(JSON.stringify(codec.decode(kind,legacy)),JSON.stringify(payload));assert.throws(()=>codec.decode(kind,'UDL9:'+legacy));assert.throws(()=>codec.decode(kind,kind+':%ZZ'));assert.throws(()=>codec.decode(kind,kind+':'+ 'x'.repeat(kind==='UDLD1'?5000000:500000)))});
test('unknown formats rejected',()=>assert.throws(()=>codec.encode('UDL9',{})));
