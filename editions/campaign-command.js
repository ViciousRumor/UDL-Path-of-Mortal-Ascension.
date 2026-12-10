(function(root,factory){const api=factory();if(typeof module==='object'&&module.exports)module.exports=api;else root.UDLCampaign=api;})(typeof globalThis!=='undefined'?globalThis:this,function(){
'use strict';
const names=['The Month of the Crimson Harvest','The Forging of the Black Arsenal','The Desecration of the Deep','The Long Shadow','The Vigil of the Bone Lord','The Great Inheritance'];
function prepare(input){if(!input||input.confirmed!==true||input.role!=='Inner Council')throw Error('Explicit Inner Council authorization required.');
const field=(key,max=200)=>{const v=input[key];if(typeof v!=='string'||!v.trim()||v.trim().length>max)throw Error('Invalid '+key);return v.trim();};
const campaign=field('campaign');if(!names.includes(campaign))throw Error('Unknown campaign.');
const date=key=>{const v=field(key);if(!/^\d{4}-\d{2}-\d{2}$/.test(v)||!Number.isFinite(Date.parse(v))||new Date(v).toISOString().slice(0,10)!==v)throw Error('Invalid '+key);return v;};
const start=date('start'),end=date('end');if(end<start)throw Error('End date precedes start date.');
return {schema:'udl.campaign-operation',version:1,campaign,start,end,leader:field('leader'),objectives:field('objectives',4000),authorization:{role:'Inner Council',reviewer:field('reviewer'),reference:field('reference',4000)},status:'Prepared',authority:'Unverified manual record',createdAt:new Date().toISOString(),favorAwarded:false};}
return {names,prepare};});
