const UDLExchange=(()=>{
 const limits=Object.freeze({UDL1:500000,UDLR1:500000,UDLH1:500000,UDLD1:5000000});
 function limit(kind){if(!Object.prototype.hasOwnProperty.call(limits,kind))throw Error('Unknown exchange format');return limits[kind]}
 function encode(kind,value){const max=limit(kind),json=JSON.stringify(value);if(typeof json!=='string')throw Error('Invalid exchange payload');const code=kind+':'+encodeURIComponent(json);if(code.length>max)throw Error('Exchange code too long');return code}
 function decode(kind,code){const max=limit(kind),prefix=kind+':';if(typeof code!=='string'||!code.startsWith(prefix)||code.length>max)throw Error('Invalid '+kind+' code');return JSON.parse(decodeURIComponent(code.slice(prefix.length)))}
 return Object.freeze({encode,decode});
})();