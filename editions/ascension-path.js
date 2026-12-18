'use strict';
(()=>{
const root=document.getElementById('ascension-path');if(!root)return;
const el=(tag,value)=>{const n=document.createElement(tag);if(value!==undefined)n.textContent=value;return n;};
const key='udl-ascension-plan-v1';let plan={};try{const v=JSON.parse(localStorage.getItem(key)||'{}');if(v&&typeof v==='object'&&!Array.isArray(v))plan=v;}catch{}
const progressKey='udl-ascension-objectives-v1';let progress={};try{const v=JSON.parse(localStorage.getItem(progressKey)||'{}');if(v&&typeof v==='object'&&!Array.isArray(v))progress=v;}catch{}
const rank=el('select');for(const name of ['Recruit','Initiate','Squire','Knight'])rank.append(el('option',name));rank.value='Initiate';const label=el('label','Explore a rank (does not change your official rank)');label.append(rank);root.append(label);label.className='ascension-rank-label';rank.className='ascension-rank-native';const rankChoices=el('div');rankChoices.className='ascension-rank-choices';rankChoices.setAttribute('role','group');rankChoices.setAttribute('aria-label','Explore Initiate or Squire');for(const name of ['Initiate','Squire']){const b=el('button',name);b.type='button';b.setAttribute('aria-pressed',String(rank.value===name));b.onclick=()=>{rank.value=name;rank.dispatchEvent(new Event('change'));};rankChoices.append(b);}rank.addEventListener('change',()=>{for(const b of rankChoices.children)b.setAttribute('aria-pressed',String(b.textContent===rank.value));});
const output=el('div');root.append(output);let pathTree=null;output.addEventListener('change',()=>{if(pathTree)pathTree.update();});
fetch('../editions/data.json').then(r=>{if(!r.ok)throw Error('Catalog unavailable');return r.json();}).then(data=>{
function render(){output.replaceChildren();pathTree=null;const name=rank.value;const required=name==='Initiate'||name==='Squire'?((window.UDLPicks&&UDLPicks.RULES[name]&&UDLPicks.RULES[name].oath)||(name==='Initiate'?30:80)):0;const quests=data.quests.filter(q=>q.rank===name);const P=window.UDLPicks;const pickRule=P&&P.RULES[name];const lastStep=P?P.finalStep(data.quests,name):null;const picks=()=>P?P.pickable(data.quests,name).filter(q=>plan[q.id]===true):[];let mandatory=[...picks(),...(lastStep?[lastStep]:[])];const pathMandatory=()=>reviewedPath?quests.filter(q=>reviewedPath.draft.mandatoryQuestIds.includes(q.id)):[...picks(),...(lastStep?[lastStep]:[])];const mandatoryTarget=()=>reviewedPath&&!(P&&P.picked(reviewedPath.draft))?(name==='Initiate'?150:320):pickRule?pickRule.picks*pickRule.favor:0;const elective=quests.filter(q=>q.type==='Elective');const chosen=elective.filter(q=>plan[q.id]===true);
output.append(el('p','Draft path only. Inner Council alone approves the path and verifies deeds. A Squire’s Mentor sees the path and may add a note. No Favor is awarded by selecting nodes.'));
if(!required){output.append(el('p',name==='Recruit'?'Play alongside UDL. Formal admission starts Initiate service. No mandatory Favor or minimum time.':'Continue service as a Knight. Mentor assignments are made by Inner Council.'));return;}
const next = el('section');
next.className = 'ascension-next-action';
next.setAttribute('aria-labelledby', 'ascension-next-heading');
const nextHeading = el('h3', 'What should I do next?');
nextHeading.id = 'ascension-next-heading';
const nextDescription = el('p');
nextDescription.setAttribute('aria-live', 'polite');
const nextButton = el('button');
nextButton.type = 'button';
const nextDecision = el('button', 'Open a returned Path decision');
nextDecision.type = 'button';
nextDecision.className = 'ascension-next-secondary';
next.append(nextHeading, nextDescription, nextButton, nextDecision);
output.append(rankChoices, next);
let nextReady = false;
let pathFeedback = null;
let judgmentsLoaded = false;
output.append(el('h3','Promotion requirements'),el('p',name==='Initiate'?'Serve for 30 days. Pick and complete 15 Mandatory quests for 150 Favor, then finish with The Last Rite. Swear Oaths worth 200 Favor. Your Path quests include Legacy Challenges. An authorized decision is required.':'Serve for three calendar months. Pick and complete 15 Mandatory quests for 225 Favor, swear Oaths worth 275 Favor, and earn 100 Favor from your Epic Quest. Complete the Legacy Challenges your Path quests ask for, serve your Sacred Order, and complete your Mentor evaluation and conduct review. Inner Council approval and the ceremony are also required.'));
let reviewedPath=null;const rememberedKey='udl-reviewed-path-v1';function rememberPath(record){try{const saved=JSON.parse(localStorage.getItem(rememberedKey)||'{}');if(record)saved[name]=record;else delete saved[name];localStorage.setItem(rememberedKey,JSON.stringify(saved));}catch{}}let proposedOrder=null;let proposedEpic=null;let deedRecords=[];let creditRecords=[];const cellsBox=el('div');cellsBox.className='path-cells';cellsBox.setAttribute('aria-live','polite');const status=el('p');status.setAttribute('aria-live','polite');output.append(cellsBox,status);const blockers=el('section');blockers.className='ascension-blockers';appendPlannerPanel(blockers,'Promotion checklist');const chosenPath=el('section');chosenPath.className='ascension-chosen-path';
const questOpeners = new Map();
const preparedPetitions = new Map();
function clearReviewedPath() {
  reviewedPath = null;
  pathFeedback = null;
  judgmentsLoaded = false;
  for (const clear of preparedPetitions.values()) clear('Path changed. Review the Council decision and prepare a new petition.');
}
function refresh(){mandatory=pathMandatory();if(pathTree)pathTree.update();if(nextReady)renderNextAction();const selected=elective.filter(q=>plan[q.id]===true);const favor=selected.reduce((n,q)=>n+q.favor,0);const recorded=reviewedPath?deedRecords.filter(r=>r.status==='Verified'&&r.petition?.draftId===reviewedPath.draft.draftId):[];const verifiedIds=new Set(recorded.map(r=>r.petition?.questId));const mandatoryRecorded=mandatory.filter(q=>verifiedIds.has(q.id)).reduce((n,q)=>n+q.favor,0);const electiveRecorded=selected.filter(q=>verifiedIds.has(q.id)).reduce((n,q)=>n+q.favor,0);{const isPick=!!pickRule&&!(reviewedPath&&!(P&&P.picked(reviewedPath.draft)));const pickedCount=mandatory.filter(q=>!lastStep||q.id!==lastStep.id).length;const plannedMandatory=isPick?pickedCount*pickRule.favor:mandatory.reduce((n,q)=>n+q.favor,0);const mTarget=mandatoryTarget();const epicQ=proposedEpic&&data.quests.find(x=>x.id===proposedEpic);const cell=(label,value,sub,state)=>{const d=el('div');d.className='path-cell path-cell-'+state;d.append(el('small',label),el('strong',value),el('span',sub));return d;};const cells=[cell('Mandatory',plannedMandatory+' / '+mTarget,isPick?pickedCount+' of '+pickRule.picks+' picked':pickedCount+' assigned',plannedMandatory>=mTarget?'met':'short'),cell('Sworn Oaths',favor+' / '+required,selected.length+' Oath'+(selected.length===1?'':'s')+' chosen',favor>=required?'met':'short')];if(name==='Squire')cells.push(cell('Epic Quest',epicQ?'Proposed':'Not chosen',epicQ?epicQ.name:'Choose with your Mentor',epicQ?'epic':'short'));cells.push(cell('Oath Favor',(plannedMandatory+favor)+' / '+(mTarget+required),name==='Squire'?(mTarget+required+100)+' with the Epic Quest':'Mandatory and Oaths',plannedMandatory+favor>=mTarget+required?'met':'short'));cellsBox.replaceChildren(...cells);status.textContent='Official credited Favor: not connected.';}const complete=q=>{const objectives=Array.isArray(q.objectives)&&q.objectives.length?q.objectives:[q.body];return Array.isArray(progress[q.id])&&objectives.every(x=>progress[q.id].includes(x));};const credits=reviewedPath?creditRecords.filter(c=>c.draftId===reviewedPath.draft.draftId):[];const total=category=>credits.filter(c=>c.category===category).reduce((n,c)=>n+c.favor,0);const pending=mandatory.filter(q=>!complete(q));const electivePending=selected.filter(q=>!complete(q));blockers.replaceChildren(el('h3','What must I do to continue down the Path?'),el('p','Use this checklist to plan your work. Inner Council confirms when you are eligible for promotion.'));const list=el('ul');const add=(label,detail)=>{const li=el('li');li.append(el('strong',label),el('p',detail));list.append(li);};add('Sworn Oaths',favor>=required?'You have planned enough Favor. Inner Council still needs to verify your work.':(required-favor)+' more Oath Favor must be sworn.');add('Mandatory objectives',pending.length?pending.length+' assignments with outstanding personal objectives: '+pending.map(q=>q.name).join(', '):'All mandatory objectives personally marked complete. Verification pending.');add('Oath objectives',electivePending.length?electivePending.length+' selected assignments with outstanding objectives: '+electivePending.map(q=>q.name).join(', '):'No outstanding objectives in your Sworn Oaths.');for(const [category,target] of [['Mandatory',mandatoryTarget()],['Elective',required],...(name==='Squire'?[['Epic',100]]:[])]){const amount=total(category);add(category+' Favor reconciliation',reviewedPath&&credits.length?amount+' / '+target+' imported credits. '+(amount>=target?'recorded target reached, official confirmation required':(target-amount)+' additional Favor not represented in imported credits'):'Official credit unknown. Import matching judgments and credits.');}add('Minimum service',name==='Initiate'?'30 days. Official entry date not connected.':'Three calendar months. Official entry date not connected.');add('Legacy Challenges','Done through your Path quests and Oaths. Favor comes from the quest, never from the Challenge. In-game Legacy Points do not count.');if(name==='Squire'){add('Mentorship and plan',reviewedPath?'Matching Inner Council approval loaded. Confirm current authority independently.':'Inner Council approval not connected.');const epicCredit = total('Epic');
const epicJudgment = reviewedPath && deedRecords.some(record => record.schema === 'udl.epic-judgment' && record.status === 'Verified');
add('Epic Quest', epicCredit
  ? epicCredit + ' / 100 Epic Favor from imported credits. Confirm against the official Black Ledger.'
  : epicJudgment
    ? 'Verified Epic judgment loaded. Load the matching Favor credit for reconciliation.'
    : '100 verified Epic Quest Favor required. Load the judgment and credit when available.');add('Additional requirements','Sacred Order service, Mentor evaluation, conduct review and ceremony require official records.');}else add('Plan approval',reviewedPath?'Matching manual Council approval loaded. Official confirmation required.':'Inner Council approval not connected.');add('Deed verification and final judgment',reviewedPath?'Imported judgments cover '+mandatory.filter(q=>verifiedIds.has(q.id)).length+' / '+mandatory.length+' mandatory assignments and '+electiveRecorded+' / '+required+' Oath Favor proposed. Official credit and final judgment remain unconfirmed.':'Inner Council decisions and credited Favor not connected. Personal checkmarks cannot satisfy these gates.');blockers.append(list);chosenPath.replaceChildren(el('h3','Your Chosen Path'),el('p',mandatory.length+' required assignments - '+selected.length+' Sworn Oaths - '+favor+' / '+required+' planned Oath Favor'));const requiredList=el('details');requiredList.append(el('summary','Mandatory assignments ('+mandatory.length+')'));const electiveList=el('details');electiveList.open=true;electiveList.append(el('summary','Your Sworn Oaths ('+selected.length+')'));for(const [rows,host] of [[mandatory,requiredList],[selected,electiveList]]){const ul=el('ul');for(const q of rows){const li=el('li');const openQuest = el('button', q.name);
openQuest.type = 'button';
openQuest.setAttribute('aria-controls', 'ascension-quest-' + q.id);
openQuest.onclick = questOpeners.get(q.id);
li.append(openQuest,el('p',q.activity+' - '+q.favor+' Favor - '+(complete(q)?'Objectives reported by the member complete':'Objectives outstanding')+(reviewedPath&&deedRecords.some(r=>r.petition?.draftId===reviewedPath.draft.draftId&&r.petition?.questId===q.id)?' - Recorded judgment: '+deedRecords.filter(r=>r.petition?.draftId===reviewedPath.draft.draftId&&r.petition?.questId===q.id).at(-1).status:'')));ul.append(li);}host.append(ul);}if(!selected.length)electiveList.append(el('p','Choose your Oaths from any category above.'));const accounting=el('section');accounting.append(el('h4','Favor reconciliation'),el('p','Planned Oath Favor: '+favor+' / '+required),el('p',reviewedPath?'Imported verified mandatory deeds: '+mandatoryRecorded+' / '+mandatory.reduce((n,q)=>n+q.favor,0)+' proposed Favor':'Imported verified mandatory deeds: unknown'),el('p',reviewedPath?'Imported verified Oath deeds: '+electiveRecorded+' / '+required+' proposed Favor':'Imported verified Oath deeds: unknown'),el('p',reviewedPath&&creditRecords.length?'Imported manual credits: '+creditRecords.filter(c=>c.category==='Mandatory').reduce((n,c)=>n+c.favor,0)+' mandatory / '+creditRecords.filter(c=>c.category==='Elective').reduce((n,c)=>n+c.favor,0)+' Oath / '+creditRecords.filter(c=>c.category==='Epic').reduce((n,c)=>n+c.favor,0)+' Epic Favor. Official ledger confirmation still required.':'Official credited Favor: unknown. Reconcile against the authorized Black Ledger. Imported judgments are not credits.'));chosenPath.append(requiredList,electiveList,accounting);}


const electiveControls = new Map();
function saveElectivePlan() {
  try {
    localStorage.setItem(key, JSON.stringify(plan));
  } catch {
    status.textContent += ' Local save unavailable.';
  }
}
function group(title,rows,optional,showCategory){const section=el('section');section.append(el('h3',title));const grid=el('div');grid.className='ascension-nodes';const panel=el('div');panel.className='ascension-inspector';section.append(grid,panel);for(const q of rows){const details=el('div');details.hidden=true;const node=UDLQuestCards.trigger(q);node.setAttribute('aria-expanded','false');details.id='ascension-quest-'+q.id;node.setAttribute('aria-controls',details.id);node.classList.toggle('selected',optional&&plan[q.id]===true);const isPick=q.type==='Mandatory';function setQuestOpen(open) {
  for (const child of panel.children) child.hidden = true;
  for (const button of grid.children) button.setAttribute('aria-expanded', 'false');
  details.hidden = !open;
  node.setAttribute('aria-expanded', String(open));
}
node.onclick = () => setQuestOpen(details.hidden);
let evidenceField;
questOpeners.set(q.id, target => {
  showCategory(true);
  setQuestOpen(true);
  if (target === 'evidence' && evidenceField) {
    evidenceField.focus();
    return;
  }
  const heading = details.querySelector('h4');
  heading.tabIndex = -1;
  heading.focus();
});
grid.append(node);details.append(el('h4',q.name+': '+q.favor+' Favor'),el('p',['Quest ID: '+q.id,q.activity,UDLCatalog.sacredOrder(q)].filter(Boolean).join(' - ')),el('h4','What this task is'),el('p',q.name+': '+q.type+' '+q.activity+' assignment.'));const {narrative,objectives}=UDLQuestCards.textParts(q);const body=el('div',narrative);body.style.whiteSpace='pre-wrap';details.append(body,el('h4','What you must do'));const list=el('ul');const taskObjectives=objectives.length?objectives:[q.body];const count=el('p');count.setAttribute('aria-live','polite');const nodeCount=el('small');node.append(nodeCount);const done=()=>Array.isArray(progress[q.id])?progress[q.id]:[];function updateCount(){const n=taskObjectives.filter(x=>done().includes(x)).length;count.textContent=n+' / '+taskObjectives.length+' personally marked complete. '+(n===taskObjectives.length?'Prepare evidence for Inner Council.':'Objectives remain outstanding.');nodeCount.textContent=n+'/'+taskObjectives.length+' reported by the member';}for(const objective of taskObjectives){const li=el('li'),label=el('label'),check=el('input');check.type='checkbox';check.checked=done().includes(objective);label.append(check,document.createTextNode(' '+objective));li.append(label);list.append(li);check.onchange=()=>{progress[q.id]=check.checked?[...new Set([...done(),objective])]:done().filter(x=>x!==objective);updateCount();preparedPetitions.get(q.id)?.('Objectives changed. Prepare a new petition.');refresh();try{localStorage.setItem(progressKey,JSON.stringify(progress));}catch{count.textContent+=' Local save unavailable.';}};}updateCount();details.append(list,count,el('h4','How to complete it'));const steps=el('ol');for(const step of (Array.isArray(q.completionSteps)&&q.completionSteps.length?q.completionSteps:['Confirm the assignment scope and approved path before starting.',...objectives,'Collect the evidence listed below and submit it to the Black Ledger.','Await Inner Council verification. Respond to any request for corrections.']))steps.append(el('li',step));details.append(steps);if(q.instructionStatus||(!q.completionSteps&&!objectives.length))details.append(el('p','Detailed task-specific guidance is pending review. Confirm any unclear measurable completion criteria with Inner Council before undertaking this assignment.'));details.append(el('h4','Evidence and verification'),el('p',q.verification),el('p','Inner Council alone verifies deeds and authorizes Favor. Knight or Mentor testimony is supporting evidence only.'),el('p','Official status: not verified in this planner.'));if(q.type==='Mandatory'||q.type==='Elective'){const evidence=el('textarea');evidenceField=evidence;evidence.rows=4;evidence.maxLength=12000;evidence.setAttribute('aria-label','Evidence for '+q.name);const submit=el('button','Prepare deed evidence');submit.type='button';const petitionOut=el('textarea');petitionOut.hidden=true;petitionOut.readOnly=true;petitionOut.rows=5;petitionOut.setAttribute('aria-label','Deed petition for '+q.name);const feedback=el('p');feedback.setAttribute('role','status');details.append(el('h4','Submit your deed'),el('p','Load your approved Path decision below before preparing evidence. Include official evidence references and descriptions.'),evidence,submit,petitionOut);
const copyPetition = el('button', 'Copy evidence petition');
copyPetition.type = 'button';
copyPetition.disabled = true;
details.append(copyPetition, feedback);

function clearPetition(message) {
  petitionOut.value = '';
  petitionOut.hidden = true;
  copyPetition.disabled = true;
  feedback.textContent = message;
  preparedPetitions.delete(q.id);
}
copyPetition.onclick = async () => {
  const packet = petitionOut.value;
  try {
    await navigator.clipboard.writeText(packet);
    if (petitionOut.value === packet) feedback.textContent = 'Copied. Send the petition and proof privately to Inner Council.';
  } catch {
    if (petitionOut.value === packet) {
      petitionOut.focus();
      petitionOut.select();
      feedback.textContent = 'Copy the selected petition manually, then send it and your proof privately to Inner Council.';
    }
  }
};
submit.onclick=()=>{try{if(!reviewedPath)throw Error('Load a matching Council-approved Path first');if(q.type==='Elective'&&window.UDLBoneTree&&UDLBoneTree.governs(reviewedPath.draft)){const gate=UDLBoneTree.evidenceOpen(data.quests,q,deedRecords.filter(r=>r.status==='Verified'&&r.petition?.draftId===reviewedPath.draft.draftId).map(r=>r.petition.questId),P&&P.picked(reviewedPath.draft)?reviewedPath.draft.mandatoryQuestIds:undefined);if(!gate.open)throw Error(gate.reason);}if(!taskObjectives.every(x=>done().includes(x)))throw Error('Complete and mark the required objectives first');const petition=UDLDeeds.petition(reviewedPath,q.id,evidence.value,data.quests);petitionOut.value=JSON.stringify(petition,null,2);
petitionOut.hidden = false;
copyPetition.disabled = false;
preparedPetitions.set(q.id, clearPetition);
feedback.textContent = 'Send the prepared petition and supporting proof privately to Inner Council.';
}catch(e){clearPetition(e.message)}};
evidence.oninput=()=>clearPetition('Evidence changed. Prepare a new petition.');}if(optional){const l=el('label'),b=el('input');b.type='checkbox';b.checked=plan[q.id]===true;electiveControls.set(q.id,{input:b,node});l.append(b,document.createTextNode(isPick?' Pick as one of my 15 Mandatory quests':' Include in my planned path'));const treeNote=el('p');treeNote.setAttribute('role','status');b.onchange=()=>{treeNote.textContent='';if(isPick){if(b.checked&&picks().length>=pickRule.picks){b.checked=false;treeNote.textContent='You have picked '+pickRule.picks+'. Remove one before you add another.';return;}clearDraft('Mandatory picks updated. Generate a new draft before sharing.');plan[q.id]=b.checked;node.classList.toggle('selected',b.checked);resetReviewedRecords();saveElectivePlan();return;}if(window.UDLBoneTree){const ids=elective.filter(x=>x.id!==q.id&&plan[x.id]===true).map(x=>x.id);if(b.checked&&!UDLBoneTree.canAdd(data.quests,q,ids)){b.checked=false;treeNote.textContent=UDLBoneTree.blocked?UDLBoneTree.blocked(data.quests,q,ids):'This row opens once the Oaths below it in '+UDLBoneTree.BRANCHES[UDLBoneTree.branchOf(q.activity)].name+' add up to '+q.favor+' Favor.';return;}if(!b.checked&&!UDLBoneTree.canRemove(data.quests,q,[...ids,q.id])){b.checked=true;treeNote.textContent='Remove the Oaths above it first. They need its Favor.';return;}}clearDraft('Sworn Oaths updated. Generate a new draft before sharing.');plan[q.id]=b.checked;node.classList.toggle('selected',b.checked);resetReviewedRecords();saveElectivePlan();};details.append(l,treeNote);}panel.append(details);}output.append(section);}
const categoryFor=q=>q.type==='Epic'?'Epic Quests':q.type==='Campaign'?'Grand Campaigns':q.activity;
const categories=['PvP','PvE','Guild service','Logistics','Legacy','Roleplay','Reconnaissance','Terror','Epic Quests','Grand Campaigns'];
const symbols=['⚔','⛨','☠','⚒','◆','▤','◉','♛','⚑'];
const treeHost=el('div');output.append(treeHost);output.append(el('h3','Choose your own Path'),el('p','Explore categories and swear your Oaths across them. Once Inner Council approves your Path, your Oaths are binding like the mandatory quests. Epic and campaign frameworks are displayed separately. They do not count toward the elective target here.'));
const tabs=el('div');tabs.className='ascension-nodes ascension-categories';output.append(tabs);const panels=[];for(const [i,category] of categories.entries()){const rows=quests.filter(q=>categoryFor(q)===category&&!q.retired&&!q.finalStep);if(!rows.length)continue;const tab=el('button');tab.type='button';tab.className='ascension-node';tab.setAttribute('aria-expanded','false');const symbol=el('span',symbols[i]);symbol.setAttribute('aria-hidden','true');tab.append(symbol,el('strong',category),el('small',rows.length+' assignments - '+rows.filter(q=>q.type==='Elective').length+' elective'));tabs.append(tab);const container=el('div');container.id='ascension-category-'+i;container.hidden=true;tab.setAttribute('aria-controls',container.id);output.append(container);container.append(el('h3',category));
function showCategory(open) {
  for (const [button, panel] of panels) {
    panel.hidden = true;
    button.setAttribute('aria-expanded', 'false');
  }
  container.hidden = !open;
  tab.setAttribute('aria-expanded', String(open));
}
const before=output.children.length;for(const [type,title] of [['Mandatory','Mandatory quests'],['Elective','Swear your Oaths'],['Epic','Epic Quest frameworks'],['Campaign','Campaign assignments']]){const subset=rows.filter(q=>q.type===type).map(q=>type==='Mandatory'&&pickRule?{...q,favor:P.favorOf(q,{mandatoryPicks:true})}:q);if(subset.length)group(type==='Mandatory'?'Mandatory quests to pick from: '+subset.length:title+': '+subset.length,subset,type==='Elective'||(type==='Mandatory'&&Boolean(pickRule)),showCategory);}while(output.children.length>before)container.append(output.children[before]);panels.push([tab,container]);tab.onclick=()=>showCategory(container.hidden);}output.append(chosenPath);refresh();
const campaigns=[['The Month of the Crimson Harvest',1,8,'PvP, warbands, honor and Legacy.'],['The Forging of the Black Arsenal',9,16,'Crafting, gathering and logistics.'],['The Desecration of the Deep',17,24,'Dungeons, raids, equipment and Legacy.'],['The Long Shadow',25,32,'Reconnaissance, territory, exploration and recruitment.'],['The Vigil of the Bone Lord',33,40,'History, ceremonies and traditions.'],['The Great Inheritance',41,49,'Four weeks: Awakening of Mortals. Forging of the Inheritance. Conquest of the Forgotten. Inheritance of Blood. Conclude with Ceremony of Inheritance.']];const campaignSection=el('section');campaignSection.append(el('h3','The Grand Campaigns of Myrkul'),el('p','Explore the established campaign assignments for your rank. Catalog entries do not establish that a campaign is active or that participation has been authorized.'));const campaignGrid=el('div');campaignGrid.className='ascension-nodes';const campaignPanel=el('div');campaignPanel.id='grand-campaign-panel';campaignPanel.className='ascension-inspector';const campaignButtons=[];for(const [title,first,last,description] of campaigns){const rows=data.quests.filter(q=>q.type==='Campaign'&&q.rank===name&&Number(q.id.split('-').at(-1))>=first&&Number(q.id.split('-').at(-1))<=last);const b=el('button');b.type='button';b.className='ascension-node';b.setAttribute('aria-expanded','false');b.setAttribute('aria-controls',campaignPanel.id);b.append(el('strong',title),el('small',rows.length+' assignments'));campaignGrid.append(b);campaignButtons.push(b);b.onclick=()=>{const open=b.getAttribute('aria-expanded')!=='true';for(const x of campaignButtons)x.setAttribute('aria-expanded','false');campaignPanel.replaceChildren();if(!open)return;b.setAttribute('aria-expanded','true');campaignPanel.append(el('h4',title),el('p',description));for(const q of rows){const detail=el('details');detail.append(el('summary',q.name+': '+q.favor+' potential Favor'),el('p',q.body),el('p',q.verification),el('p','Campaign activation, assignment authorization and official Favor treatment must be confirmed by Inner Council.'));campaignPanel.append(detail);}};}campaignSection.append(campaignGrid,campaignPanel);output.append(campaignSection);
let setOrderChoice, setEpicChoice;
const orderNames=['The Reapers','The Black Sentinels','The Cryptwalkers','The Eyes of Myrkul','The Boneforged','The Heralds of the Grave','The Reliquarians'];if(name==='Squire'){const descriptions=['PvP, soul harvesting, offensive operations, combat and PvP Legacy.','Defense, rescue, patrols, reinforcement and member assistance.','Dungeons, raids, equipment, encounter mastery and PvE Legacy.','Reconnaissance, strategy, exploration and intelligence.','Crafting, gathering, consumables and logistics.','Recruitment, ceremonies, history, mentorship and roleplay.','Legacy acquisition, alts, professions, exploration and talent knowledge.'];const section=el('section');section.append(el('h3','The Seven Sacred Orders'),el('p','A Squire earns the title of the Order with the most verified quest completions. Tied totals leave the title pending. You can propose an Order as a planning preference. All Squires must demonstrate fundamental PvP and PvE competence.'));const grid=el('div');grid.className='ascension-nodes sacred-grid';const detail=el('div');detail.className='ascension-inspector';const notice=el('p','No Order proposed.');const buttons=[];
setOrderChoice = order => {
  proposedOrder = order;
  notice.textContent = proposedOrder ? 'Proposed Order: ' + proposedOrder : 'No Order proposed.';
  for (const [index, button] of buttons.entries()) button.classList.toggle('selected', orderNames[index] === proposedOrder);
  const control = detail.querySelector('[data-order-choice]');
  if (control) control.textContent = control.dataset.orderChoice === proposedOrder ? 'Remove proposed Order' : 'Propose this Order';
};
for(const [i,order] of orderNames.entries()){const b=el('button');b.type='button';b.className='ascension-node';b.setAttribute('aria-expanded','false');b.setAttribute('aria-controls','sacred-order-detail');b.append(el('span',['⚔','⛨','☠','◉','⚒','▤','◆'][i]),el('strong',order));grid.append(b);buttons.push(b);b.onclick=()=>{const open=b.getAttribute('aria-expanded')!=='true';for(const x of buttons)x.setAttribute('aria-expanded','false');detail.replaceChildren();if(!open)return;b.setAttribute('aria-expanded','true');const panel=el('div');panel.append(el('h4',order),el('p',descriptions[i]),el('p','Discuss suitable assignments and Order responsibilities with your assigned Mentor. Confirm the proposed specialization with Inner Council.'));const select=el('button',proposedOrder===order?'Remove proposed Order':'Propose this Order');select.type='button';select.dataset.orderChoice=order;select.onclick=()=>{clearDraft('Order preference updated. Generate a new draft before sharing.');setOrderChoice(proposedOrder===order?null:order);};const epic=data.quests.find(q=>q.id==='UDL-E-'+String(i+1).padStart(4,'0'));if(epic)panel.append(el('h4','Associated Epic Quest: '+epic.name),el('p',epic.body));panel.append(select);detail.append(panel);};}detail.id='sacred-order-detail';section.append(grid,detail,notice);output.append(section);}
if(name==='Squire'){const epicSection=el('section');epicSection.append(el('h3','The Epic Quest: The Final Offering'),el('p','Optional: propose a framework now. You and your Mentor choose it after your Path is approved. Completion and 100 Favor require Inner Council verification and authorization.'));const choice=el('select');choice.setAttribute('aria-label','Proposed Epic Quest framework');const empty=el('option','No proposal: choose it with my Mentor');empty.value='';choice.append(empty);for(const q of data.quests.filter(q=>q.type==='Epic'&&q.rank==='Squire')){const option=el('option',q.name);option.value=q.id;choice.append(option);}const details=el('div');
setEpicChoice = questId => {
choice.value = questId ?? '';
proposedEpic=choice.value||null;details.replaceChildren();refresh();const q=data.quests.find(x=>x.id===proposedEpic);if(q){details.append(el('h4',q.name),el('p',q.body),el('p','Six chapters: Revelation, Preparation, Ordeal, Offering, Judgment, Ascension. Mentor customization and Council approval required.'));}};
choice.onchange = () => {
  clearDraft('Epic framework updated. Generate a new draft before sharing.');
  setEpicChoice(choice.value);
};
epicSection.append(choice,details);output.append(epicSection);}
let previousDraftId=null;const handoff=el('section');const draftHeading=el('h3','Prepare your Path for Ascension');
handoff.append(draftHeading,el('p',name==='Squire'?'Generate a draft for Inner Council. Your assigned Knight Mentor sees it too and may add a note.':'Generate a draft to share privately with Inner Council.'));const member=el('input');member.type='text';member.maxLength=100;try{const admitted=JSON.parse(localStorage.getItem('udl-admission-v1')||'null');if(admitted&&admitted.schema==='udl.admission'&&typeof admitted.character==='string')member.value=admitted.character.slice(0,100);}catch{}const ml=el('label','Character name');ml.append(member);handoff.append(ml);const mentor=el('input');mentor.maxLength=100;const mt=el('label','Assigned Knight Mentor');mt.append(mentor);if(name==='Squire')handoff.append(mt);const generate=el('button','Generate Path submission draft');generate.type='button';const report=el('textarea');report.readOnly=true;report.rows=8;report.setAttribute('aria-label','Path submission draft');const notice=el('p');notice.setAttribute('aria-live','polite');const copyDraft = el('button', 'Copy Path draft');
copyDraft.type = 'button';
copyDraft.disabled = true;
// Save the draft as a file for the Black Ledger addon's inbox; the addon sends it to Inner Council in game.
const saveDraft = el('button', 'Save for the Black Ledger addon');
saveDraft.type = 'button';
saveDraft.disabled = true;
saveDraft.onclick = () => {
  if (!report.value || !window.UDLRecordBox) return;
  UDLRecordBox.saveForAddon(report.value, 'Path draft ' + member.value.trim());
  notice.textContent = 'Saved. Put the file in your Black Ledger Inbox folder and type /reload in game. The addon sends it to Inner Council.';
};
report.hidden = true;
handoff.append(generate, report, copyDraft, saveDraft, notice);
const recipient = 'Inner Council';

function clearDraft(message = '') {
  const hadDraft = Boolean(report.value);
  report.value = '';
  report.hidden = true;
  copyDraft.disabled = true;
  saveDraft.disabled = true;
  if (hadDraft || !message) notice.textContent = message;
  if (nextReady) renderNextAction();
}

copyDraft.onclick = async () => {
  const draft = report.value;
  if (!draft) return;
  const direction = 'Share it privately with ' + recipient + ' for review.';
  try {
    await navigator.clipboard.writeText(draft);
    if (report.value === draft) notice.textContent = 'Copied. ' + direction;
  } catch {
    if (report.value !== draft) return;
    report.focus();
    report.select();
    notice.textContent = 'Copy the selected draft manually. ' + direction;
  }
};
mentor.addEventListener('input', () => clearDraft('Mentor name updated. Generate a new draft before sharing.'));
generate.onclick=()=>{clearDraft();if(!member.value.trim()||(name==='Squire'&&!mentor.value.trim())){notice.textContent='Enter your character name and, for Squires, assigned Mentor.';return;}const selected=elective.filter(q=>plan[q.id]===true);if(selected.reduce((n,q)=>n+q.favor,0)<required){notice.textContent='Select enough elective Favor before preparing your draft.';return;}if(window.UDLBoneTree){const fit=UDLBoneTree.valid(data.quests,name,selected.map(q=>q.id));if(!fit.ok){notice.textContent=fit.message;return;}}if(!P){notice.textContent='The Mandatory pool rules did not load. Reload the page.';return;}const pickFit=P.valid(data.quests,name,picks().map(q=>q.id));if(!pickFit.ok){notice.textContent=pickFit.message;return;}const snapshot={schema:'udl.ascension-plan',version:1,draftId:typeof crypto.randomUUID==='function'?crypto.randomUUID():Date.now().toString(36),createdAt:new Date().toISOString(),previousDraftId,proposedOrder:name==='Squire'?proposedOrder:null,proposedEpicQuestId:name==='Squire'?proposedEpic:null,character:member.value.trim(),rank:name,mentor:name==='Squire'?mentor.value.trim():null,mandatoryPicks:true,mandatoryQuestIds:P.pathIds(data.quests,name,picks().map(q=>q.id)),electiveQuestIds:selected.map(q=>q.id),plannedElectiveFavor:selected.reduce((n,q)=>n+q.favor,0),status:'Draft',requiredApprovals:['Inner Council']};report.value=JSON.stringify(snapshot,null,2);
report.hidden = false;
copyDraft.disabled = false;
saveDraft.disabled = !window.UDLRecordBox;
notice.textContent = 'Draft ready. Share it privately with ' + recipient + ' for review.';
renderNextAction();};appendPlannerPanel(handoff,'Draft your Path');
const ledger=el('section');ledger.append(el('h3','The Black Ledger: Your deed judgments'),el('p','Load saved deed and Epic Quest judgments for the approved Path, or paste an export from Inner Council. Confirm decisions in the official Black Ledger.'));const ledgerInput=el('textarea');ledgerInput.rows=5;ledgerInput.setAttribute('aria-label','Deed judgment JSON or array');const ledgerLoad=el('button','Load local deed judgments');ledgerLoad.type='button';const ledgerImport=el('button','Inspect exported judgments');ledgerImport.type='button';const ledgerResult=el('div');ledgerResult.setAttribute('aria-live','polite');ledger.append(ledgerInput,ledgerLoad,ledgerImport,ledgerResult);function inspectDeeds(rows){judgmentsLoaded=false;creditRecords=[];deedRecords=[];ledgerResult.replaceChildren();creditResult.textContent='';try{if(!reviewedPath)throw Error('Review a matching approved Path first.');if(!Array.isArray(rows)||rows.length>2000)throw Error('Expected a judgment array of at most 2000 records.');const accepted=[];for(const row of rows){if(row?.schema==='udl.epic-judgment'){if(row.packet?.review?.customization?.draftId===reviewedPath.draft.draftId){const v=UDLEpic.judge(reviewedPath,row.packet,data.quests,{...row.review,outcome:row.status,confirmed:true});v.review.recordedAt=row.review.recordedAt;if(!Number.isFinite(Date.parse(row.review.recordedAt))||JSON.stringify(v)!==JSON.stringify(row))throw Error('Invalid Epic judgment');accepted.push(row);}continue;}if(row?.petition?.draftId!==reviewedPath.draft.draftId)continue;const check=UDLDeeds.reviewDeed(row.petition,reviewedPath,data.quests,{...row.review,outcome:row.status,confirmed:true},accepted);if(row.schema!==check.schema||row.version!==1||row.favorProposed!==check.favorProposed||row.favorAwarded!==false||!Number.isFinite(Date.parse(row.review.recordedAt)))throw Error('Invalid deed judgment record');accepted.push(row);}deedRecords=accepted;
    const latestDeeds = latestOrdinaryDeeds(accepted);
    for (const row of accepted) {
      const quest = data.quests.find(q => q.id === (row.petition?.questId || row.packet?.review?.customization?.questId));
      const entry = el('div');
      entry.append(el('p', quest.name + ': ' + row.status + ' - ' + row.review.reference + ' - ' + row.review.notes));
      const openQuest = questOpeners.get(quest.id);
      if (row.status === 'Revision required' && latestDeeds.get(quest.id) === row &&
          ['Mandatory', 'Elective'].includes(quest.type) && openQuest) {
        const reviseEvidence = el('button', 'Update evidence for ' + quest.name);
        reviseEvidence.type = 'button';
        reviseEvidence.setAttribute('aria-controls', 'ascension-quest-' + quest.id);
        reviseEvidence.onclick = () => openQuest('evidence');
        entry.append(reviseEvidence);
      }
      ledgerResult.append(entry);
    }
    if (!accepted.length) ledgerResult.textContent = 'No matching deed judgments.';
    judgmentsLoaded = true;
    return true;
  } catch (error) {
    ledgerResult.textContent = error.message;
    return false;
  } finally {
    refresh();
  }
}
function loadLocalJudgments() {
  try {
    const read = key => {
      const records = JSON.parse(localStorage.getItem(key) || '[]');
      if (!Array.isArray(records) || records.length > 2000) throw Error('Invalid local judgment history.');
      return records;
    };
    if (!reviewedPath) return inspectDeeds([]);
    const matchesPath = row => (row?.petition?.draftId ?? row?.packet?.review?.customization?.draftId) === reviewedPath.draft.draftId;
    const deeds = read('udl-deed-reviews-v1').filter(matchesPath);
    const epicJudgments = name === 'Squire' ? read('udl-epic-judgments-v1').filter(matchesPath) : [];
    const olderEpicRecords = new Set(deeds.filter(row => row?.schema === 'udl.epic-judgment').map(row => JSON.stringify(row)));
    return inspectDeeds([...deeds, ...epicJudgments.filter(row => !olderEpicRecords.has(JSON.stringify(row)))]);
  } catch (error) {
    inspectDeeds([]);
    ledgerResult.textContent = error.message;
    return false;
  }
}
ledgerLoad.onclick = loadLocalJudgments;
ledgerImport.onclick=()=>{try{const v=JSON.parse(ledgerInput.value);inspectDeeds(Array.isArray(v)?v:[v])}catch(e){ledgerResult.textContent=e.message}};
const credits=el('section');credits.append(el('h3','The Black Ledger: Recorded Favor credits'),el('p','Import the manual register after loading matching approved Path and deed judgments. Official confirmation remains necessary.'));const creditInput=el('textarea');creditInput.rows=5;creditInput.setAttribute('aria-label','Favor credit register JSON');const creditLoad=el('button','Load local Favor credits');creditLoad.type='button';const creditImport=el('button','Inspect exported credits');creditImport.type='button';const creditResult=el('p');creditResult.setAttribute('role','status');credits.append(creditInput,creditLoad,creditImport,creditResult);function inspectCredits(rows){creditRecords=[];try{if(!reviewedPath)throw Error('Load a matching approved Path first');if(!Array.isArray(rows)||rows.length>2000)throw Error('Expected credit register array');const accepted=[];for(const c of rows){if(c?.draftId!==reviewedPath.draft.draftId)continue;const deed=deedRecords.find(d=>d.status==='Verified'&&(d.petition?.questId||d.packet?.review?.customization?.questId)===c.questId&&d.review.reference===c.deedReference);if(!deed)throw Error('Matching verified deed missing for '+c.questId);const expected=(c.category==='Epic'?UDLEpic.credit:UDLDeeds.creditFavor)(reviewedPath,deed,data.quests,{...c.authorization,confirmed:true},accepted);if(!Number.isFinite(Date.parse(c.authorization.recordedAt)))throw Error('Invalid credit date');expected.authorization.recordedAt=c.authorization.recordedAt;for(const k of Object.keys(expected)){if(k==='authorization'){for(const a of Object.keys(expected.authorization))if(expected.authorization[a]!==c.authorization[a])throw Error('Invalid authorization');}else if(expected[k]!==c[k])throw Error('Credit mismatch: '+k);}accepted.push(c);}creditRecords=accepted;creditResult.textContent=accepted.length+' matching manual credits reconciled. Confirm against official ledger.';
    return true;
  } catch (error) {
    creditResult.textContent = error.message;
    return false;
  } finally {
    refresh();
  }
}
function loadLocalCredits() {
  try {
    return inspectCredits(JSON.parse(localStorage.getItem('udl-favor-credits-v1') || '[]'));
  } catch {
    inspectCredits([]);
    creditResult.textContent = 'Invalid local Favor credit history.';
    return false;
  }
}
creditLoad.onclick = loadLocalCredits;
creditImport.onclick=()=>{try{const v=JSON.parse(creditInput.value);inspectCredits(Array.isArray(v)?v:[v])}catch(e){creditResult.textContent=e.message}};
const review=el('section');review.append(el('h3','Your Path decision'),el('p','Enter your character above. Paste a Council decision or a review returned by your Knight Mentor. Council decisions saved in this browser are available in local history.'));const decisionInput=el('textarea');decisionInput.rows=5;decisionInput.setAttribute('aria-label','Path review JSON');const load=el('button','Find local Path decisions');load.type='button';const inspect=el('button','Review Path record');inspect.type='button';const result=el('div');result.setAttribute('aria-live','polite');review.append(decisionInput,load,inspect,result);appendPlannerPanel(review,'Review a Path decision');appendPlannerPanel(ledger,'Deed judgments');appendPlannerPanel(credits,'Favor records');
function resetReviewedRecords() {
  clearReviewedPath();
  creditRecords = [];
  deedRecords = [];
  ledgerResult.textContent = 'Load judgments for this Path again.';
  creditResult.textContent = '';
  refresh();
}

function requireMatchingMember(draft) {
  if (!member.value.trim() || draft.character.trim().toLowerCase() !== member.value.trim().toLowerCase() || draft.rank !== name) {
    throw Error('Decision does not match the entered character and explored rank');
  }
}

// Sworn Oaths only. The same controls hold the Mandatory picks, which setPickChoices restores.
function setElectiveChoices(ids, type = 'Elective') {
  const selected = new Set(ids);
  for (const [questId, {input, node}] of electiveControls) {
    if (data.quests.find(q => q.id === questId)?.type !== type) continue;
    const checked = selected.has(questId);
    plan[questId] = checked;
    input.checked = checked;
    node.classList.toggle('selected', checked);
  }
  // A retired quest has no control any more: it leaves the choices too.
  for (const q of quests) if (q.type === type && !selected.has(q.id) && !electiveControls.has(q.id) && plan[q.id]) plan[q.id] = false;
}

function latestOrdinaryDeeds(records) {
  const latest = new Map();
  for (const row of records) {
    if (row.schema !== 'udl.deed-review') continue;
    const id = row.petition.questId;
    const previous = latest.get(id);
    if (!previous || Date.parse(row.review.recordedAt) >= Date.parse(previous.review.recordedAt)) latest.set(id, row);
  }
  return latest;
}

function appendPlannerPanel(section, title) {
  const panel = el('details');
  panel.className = 'mortal-workflow-panel';
  panel.append(el('summary', title), section);
  output.append(panel);
}

function focusPlannerControl(control) {
  for (let parent = control.parentElement; parent; parent = parent.parentElement) {
    if (parent instanceof HTMLDetailsElement) parent.open = true;
  }
  control.focus();
}

function focusSection(section) {
  const heading = section.querySelector('h3');
  heading.tabIndex = -1;
  focusPlannerControl(heading);
}

function focusDecision() {
  focusSection(review);
}

function nextAction() {
  if (!reviewedPath) {
    const feedback = {
      'mentor-revision': 'Your Mentor returned feedback on this draft.',
      'council-revision': 'Inner Council returned feedback on this draft.',
      'awaiting-council': 'Your Mentor approved the draft. Load the Council decision when it arrives.',
      'electives-mismatch': 'This browser’s Sworn Oaths differ from the approved Path.',
      rejected: 'Inner Council rejected the draft. Read the decision before preparing another draft.'
    }[pathFeedback];
    if (feedback) return ['Open Path feedback', feedback, focusDecision];
    if (report.value) {
      return ['Open your prepared draft', 'Share the prepared draft privately with ' + recipient + ' for review.', () => focusPlannerControl(copyDraft)];
    }
    const electiveFavor = elective.filter(q=>plan[q.id]===true).reduce((sum,q)=>sum+q.favor,0);
    if (electiveFavor < required) {
      return ['Explore quests to swear as Oaths', 'Choose ' + (required-electiveFavor) + ' more elective Favor for your draft.',
        () => tabs.querySelector('button')?.focus()];
    }
    return ['Prepare your Path draft', 'Enter your character details and prepare a draft for ' + recipient + '.', focusPathDraft];
  }

  if (!judgmentsLoaded) {
    return ['Load saved deed judgments', 'Check this browser for saved judgments, or paste a judgment from Inner Council below.', () => {
      if (!loadLocalJudgments()) focusSection(ledger);
    }];
  }
  const approvedIds = new Set([...reviewedPath.draft.mandatoryQuestIds, ...reviewedPath.draft.electiveQuestIds]);
  const ordinary = [...mandatory, ...elective].filter(q=>approvedIds.has(q.id));
  const latest = latestOrdinaryDeeds(deedRecords);
  const revision = ordinary.find(q=>latest.get(q.id)?.status === 'Revision required');
  if (revision) {
    return ['Revise deed evidence', revision.name + ' needs changes. Review Council’s feedback and update your evidence.',
      () => {
        const first = ledgerResult.querySelector('button[aria-controls="ascension-quest-' + revision.id + '"]');
        if (first) focusPlannerControl(first);
        else focusSection(ledger);
      }];
  }
  const outstanding = ordinary.filter(q=>!latest.has(q.id));
  const ready = outstanding.find(q=>{
    const {objectives} = UDLQuestCards.textParts(q);
    const marks = progress[q.id];
    return Array.isArray(marks) && (objectives.length ? objectives : [q.body]).every(objective=>marks.includes(objective));
  });
  if (ready) {
    return ['Open evidence form', 'You marked the objectives for ' + ready.name + ' complete. Prepare or review your evidence petition.',
      () => questOpeners.get(ready.id)('evidence')];
  }
  if (outstanding.length) {
    const quest = outstanding[0];
    return ['Open next quest', 'Continue ' + quest.name + ' and mark the objectives as you complete them.',
      () => questOpeners.get(quest.id)()];
  }
  if (ordinary.some(q=>latest.get(q.id)?.status === 'Rejected')) {
    return ['Open Council judgments', 'A deed was rejected. Read the judgment before doing further work for that quest.', () => focusSection(ledger)];
  }
  if (ordinary.some(q=>!creditRecords.some(credit=>credit.questId===q.id))) {
    return ['Open Favor records', 'Verified deeds are loaded. Load their matching Favor credits when available.', () => focusSection(credits)];
  }
  const epic = document.getElementById('epic-member');
  if (name === 'Squire' && epic && !creditRecords.some(credit=>credit.category==='Epic')) {
    return ['Open your Epic Quest', 'Check your Mentor’s framework and the Council decision for your Epic Quest.', () => {
      epic.open = true;
      epic.querySelector('summary').focus();
    }];
  }
  return ['Review promotion checklist', 'Review your remaining requirements against the official guild records.', () => focusSection(blockers)];
}

function renderNextAction() {
  const [label, description, open] = nextAction();
  if (nextDescription.textContent !== description) nextDescription.textContent = description;
  if (nextButton.textContent !== label) nextButton.textContent = label;
  nextButton.onclick = open;
  const canPasteJudgment = Boolean(reviewedPath && !judgmentsLoaded);
  nextDecision.textContent = canPasteJudgment ? 'Paste a deed judgment' : 'Open a returned Path decision';
  nextDecision.onclick = canPasteJudgment ? () => focusPlannerControl(ledgerInput) : focusDecision;
  nextDecision.hidden = !canPasteJudgment && Boolean(reviewedPath || pathFeedback);
}

function focusPathDraft() {
  draftHeading.tabIndex = -1;
  focusPlannerControl(draftHeading);
}

function appendDraftRestore(draft, predecessorId) {
  const restore = el('button', 'Restore reviewed draft choices');
  restore.type = 'button';
  restore.onclick = () => {
    setElectiveChoices(draft.electiveQuestIds);
    // A draft planned with picks brings its picks back. An older draft's fixed list leaves the picks to make.
    if (P && P.picked(draft)) setElectiveChoices(draft.mandatoryQuestIds, 'Mandatory');
    if (draft.rank === 'Squire') {
      setOrderChoice(draft.proposedOrder ?? null);
      setEpicChoice(draft.proposedEpicQuestId);
      mentor.value = draft.mentor;
    }
    previousDraftId = predecessorId;
    clearDraft();
    notice.textContent = 'Reviewed choices restored. Make your changes before generating a new draft.';
    refresh();
    saveElectivePlan();
    focusPathDraft();
  };
  const fields = draft.rank === 'Squire'
    ? 'Squire Sworn Oaths, Mentor name, Sacred Order preference, and Epic Quest framework'
    : 'Initiate Oaths';
  result.append(el('p', 'Restoring replaces this browser’s ' + fields + ' with the choices in the reviewed draft.'), restore);
}

function showMentorNote(record) {
  resetReviewedRecords();
  let expected;
  try {
    if (record.version !== 1 || record.authority !== 'Non-binding Mentor note' || !Number.isFinite(Date.parse(record.note?.recordedAt))) throw Error();
    expected = UDLPathReview.mentorNote(record.draft, data.quests, {mentor: record.note.mentor, note: record.note.text, recordedAt: record.note.recordedAt});
  } catch { throw Error('Invalid Mentor note.'); }
  requireMatchingMember(expected.draft);
  pathFeedback = 'awaiting-council';
  renderNextAction();
  result.replaceChildren(
    el('h4', 'Mentor note - Awaiting Inner Council'),
    el('p', 'Assigned Knight Mentor: ' + expected.note.mentor),
    el('p', 'Mentor note: ' + expected.note.text),
    el('p', 'The note is advice for Inner Council and approves nothing. Load the Council decision here once you receive it.')
  );
}
function showMentorReview(record) {
  resetReviewedRecords();
  const expected = UDLPathReview.mentorReview(record.draft, data.quests, record.review);
  if (record.version !== expected.version || record.status !== expected.status ||
      record.authority !== expected.authority || !Number.isFinite(Date.parse(record.review.recordedAt))) {
    throw Error('Invalid Mentor review.');
  }
  requireMatchingMember(record.draft);
  const approved = record.review.outcome === 'Approved';
  pathFeedback = approved ? 'awaiting-council' : 'mentor-revision';
  renderNextAction();
  result.replaceChildren(
    el('h4', approved ? 'Mentor approved - Awaiting Inner Council' : 'Mentor requests revisions'),
    el('p', 'Assigned Knight Mentor: ' + record.review.reviewer),
    el('p', 'Reference: ' + record.review.reference),
    el('p', 'Mentor feedback: ' + record.review.notes),
    el('p', approved
      ? 'Your assigned Mentor forwards this review to Inner Council. Load the Council decision here once it arrives.'
      : 'Update your plan from this feedback, generate a new draft, and send it privately to your assigned Mentor.')
  );
  ledgerResult.textContent = 'Load the approved Council decision before loading deed judgments.';
  if (!approved) {
    const editDraft = el('button', 'Return to your Path draft');
    editDraft.type = 'button';
    editDraft.onclick = focusPathDraft;
    result.append(editDraft);
    appendDraftRestore(record.draft, record.draft.previousDraftId ?? null);
  }
}

function show(record){resetReviewedRecords();UDLPathReview.councilReview(record.draft,data.quests,record.mentorReview,{...record.review,confirmed:true});if(record.schema!=='udl.ascension-council-review'||record.status!==record.review.outcome)throw Error('Invalid Council record');requireMatchingMember(record.draft);const selected=elective.filter(q=>plan[q.id]===true).map(q=>q.id).sort();const matches=JSON.stringify(selected)===JSON.stringify([...record.draft.electiveQuestIds].sort());result.replaceChildren(el('h4','Recorded decision: '+record.status),el('p','Reference: '+record.review.reference),el('p','Council feedback: '+record.review.notes),el('p',matches?'Your current Oaths match this draft.':'Your Sworn Oaths in this browser differ from the submitted draft.'),el('p','Manual record only. Confirm with Inner Council. No verified Favor or promotion status inferred.'));if (record.status !== 'Approved') { pathFeedback = record.status === 'Revision required' ? 'council-revision' : 'rejected'; rememberPath(null); }
if (record.status === 'Approved' && !matches) pathFeedback = 'electives-mismatch';
if (record.status === 'Approved' && matches) {
  reviewedPath = record; rememberPath(record);
  const refreshSaved = el('button', 'Load saved judgments and Favor');
  refreshSaved.type = 'button';
  const refreshResult = el('p');
  refreshSaved.onclick = () => {
    if (!reviewedPath) {
      refreshResult.textContent = 'Review the matching approved Path before loading saved records.';
      return;
    }
    if (!loadLocalJudgments()) {
      refreshResult.textContent = 'Check the message under Your deed judgments.';
      return;
    }
    if (!loadLocalCredits()) {
      refreshResult.textContent = 'Check the message under Recorded Favor credits.';
      return;
    }
    refreshResult.textContent = deedRecords.length || creditRecords.length
      ? 'Loaded judgments and Favor credits for this Path. Check the record sections below.'
      : 'No saved judgments or Favor credits match this Path in this browser.';
  };
  result.append(refreshSaved, refreshResult);
}
refresh();
if (record.status === 'Approved' && !matches) {
  const approvedIds = new Set(record.draft.electiveQuestIds);
  const approvedElectives = elective.filter(quest => approvedIds.has(quest.id));
  const originalPlan = el('details');
  const list = el('ul');
  for (const quest of approvedElectives) list.append(el('li', quest.id + ' - ' + quest.name));
  originalPlan.append(el('summary', 'Sworn Oaths in the approved Path (' + approvedElectives.length + ')'), list);
  const restore = el('button', 'Use approved Sworn Oaths');
  restore.type = 'button';
  restore.onclick = () => {
    setElectiveChoices(record.draft.electiveQuestIds);
    clearDraft('Sworn Oaths updated. Generate a new draft before sharing.');
    show(record);
    saveElectivePlan();
    const heading = result.querySelector('h4');
    heading.tabIndex = -1;
    heading.focus();
  };
  result.append(originalPlan, el('p', 'Use the approved Sworn Oaths to replace this rank’s local selections, or keep your selections and request review of a revised draft.'), restore);
}
if (record.status === 'Revision required') appendDraftRestore(record.draft, record.draft.draftId);
const revise = el('button','Prepare revised Path from this decision');
revise.type = 'button';
revise.onclick = () => {
  previousDraftId = record.draft.draftId;
  clearDraft();
  notice.textContent = 'Revision linked to ' + previousDraftId + '. Generate a new draft after making changes. Fresh approvals required.';
  focusPathDraft();
};
result.append(revise);
}
decisionInput.addEventListener('input', () => {
  clearReviewedPath();
  deedRecords = [];
  creditRecords = [];
  ledgerResult.textContent = '';
  creditResult.textContent = '';
  result.textContent = 'Decision changed. Review it again.';
  refresh();
});
inspect.onclick = () => {
  try {
    const record = JSON.parse(decisionInput.value);
    const draft = record?.draft;
    // A returned decision opens on its own rank, with the member's name filled in if it is empty.
    if (draft && ['Initiate', 'Squire'].includes(draft.rank) && draft.rank !== name && [...rank.options].some(o => o.value === draft.rank)) {
      pendingReview = decisionInput.value;
      rank.value = draft.rank;
      render();
      return;
    }
    if (draft && typeof draft.character === 'string' && !member.value.trim()) member.value = draft.character.slice(0, 100);
    if (record?.schema === 'udl.ascension-mentor-note') showMentorNote(record);
    else if (record?.schema === 'udl.ascension-mentor-review') showMentorReview(record);
    else show(record);
  } catch (error) {
    result.textContent = error.message;
  }
};
load.onclick=()=>{try{if(!member.value.trim())throw Error('Enter character name first');const rows=JSON.parse(localStorage.getItem('udl-path-decisions-v1')||'[]').filter(x=>x.draft.character.trim().toLowerCase()===member.value.trim().toLowerCase()&&x.draft.rank===name);result.replaceChildren();if(!rows.length){result.textContent='No matching local decisions. Paste an exported Council decision.';return;}for(const row of rows){const b=el('button',row.status+': '+row.review.recordedAt);b.type='button';b.onclick=()=>{decisionInput.value=JSON.stringify(row,null,2);inspect.click()};result.append(b)}}catch(e){result.textContent=e.message}};
member.addEventListener('input',()=>{clearReviewedPath();deedRecords=[];creditRecords=[];creditResult.textContent='';ledgerResult.textContent='Character changed. Reload judgments.';refresh();previousDraftId=null;clearDraft('Character updated. Generate a new draft before sharing.');result.textContent='Character changed. Review the matching decision again.';decisionInput.value='';});
if (window.UDLPathTree && (name === 'Initiate' || name === 'Squire')) {
  pathTree = UDLPathTree.mount(treeHost, {
    rank: name,
    quests,
    isSelected: id => plan[id] === true,
    // The Mandatory pool: picks while planning, or the loaded approved Path's own picks. An older approved Path keeps
    // the handbook's fixed Mandatory quests.
    picks: () => reviewedPath ? (P && P.picked(reviewedPath.draft) ? reviewedPath.draft.mandatoryQuestIds.filter(id => !lastStep || id !== lastStep.id) : undefined) : picks().map(q => q.id),
    isPicked: id => reviewedPath ? reviewedPath.draft.mandatoryQuestIds.includes(id) : plan[id] === true,
    reviewing: () => Boolean(reviewedPath),
    setPicked: (id, on) => {
      if (reviewedPath) return;
      const control = electiveControls.get(id);
      if (!control || control.input.checked === on) return;
      control.input.checked = on;
      control.input.dispatchEvent(new Event('change', {bubbles: true}));
    },
    setSelected: (id, on) => {
      const control = electiveControls.get(id);
      if (!control || control.input.checked === on) return;
      control.input.checked = on;
      control.input.dispatchEvent(new Event('change', {bubbles: true}));
    },
    epic: () => proposedEpic,
    setEpic: id => {
      const choice = output.querySelector('select[aria-label="Proposed Epic Quest framework"]');
      if (!choice) return;
      choice.value = id || '';
      choice.dispatchEvent(new Event('change', {bubbles: true}));
    },
    verified: () => reviewedPath ? deedRecords.filter(r => r.status === 'Verified' && r.petition?.draftId === reviewedPath.draft.draftId).map(r => r.petition.questId) : [],
    openQuest: id => questOpeners.get(id)?.()
  });
}
if (pendingReview) {
  decisionInput.value = pendingReview;
  pendingReview = null;
  inspect.click();
  const reviewPanel = decisionInput.closest('details');
  if (reviewPanel) reviewPanel.open = true;
} else
// Re-check the last approved Path for this rank so members need not paste it on every visit.
try {
  const remembered = JSON.parse(localStorage.getItem(rememberedKey) || '{}')[name];
  if (remembered && !decisionInput.value.trim()) {
    if (!member.value.trim()) member.value = String(remembered.draft?.character || '').slice(0, 100);
    if (member.value.trim().toLowerCase() === String(remembered.draft?.character || '').trim().toLowerCase()) {
      decisionInput.value = JSON.stringify(remembered, null, 2);
      inspect.click();
    }
  }
} catch {}
nextReady = true;
renderNextAction();
}
let pendingReview=null;rank.onchange=render;render();
}).catch(()=>{output.textContent='Quest catalog unavailable. Use the rank requirements and contact a Knight.';});
})();
