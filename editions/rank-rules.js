/* Published baseline, not an authorization mechanism.
   mandatoryCount and mandatoryFavor are the handbook's fixed Mandatory quests, which Paths drafted before the
   Mandatory pool hold. New Paths pick 15 (editions/mandatory-picks.js): 150 Favor for Initiates, 225 for Squires, with 200 and 275 from Sworn Oaths (owner decision, December 17, 2026). */
const UDLRankRules=Object.freeze({
 Recruit:Object.freeze({days:0,months:0,mandatoryCount:0,mandatoryFavor:0,electiveFavor:0,epicFavor:0,totalFavor:0,description:"Play alongside UDL. No minimum duration or Favor requirement. Voluntary activities only."}),
 Initiate:Object.freeze({days:30,months:0,mandatoryCount:13,mandatoryFavor:150,electiveFavor:30,epicFavor:0,totalFavor:180,description:"Serve for 30 days. Pick and complete 15 Mandatory quests for 150 Favor, then The Last Rite. Fulfil Sworn Oaths worth 200 Favor. Legacy Challenges come through your Path quests. Inner Council approval is required."}),
 Squire:Object.freeze({days:0,months:3,mandatoryCount:15,mandatoryFavor:320,electiveFavor:80,epicFavor:100,totalFavor:500,description:"Serve for three months under a Knight Mentor. Pick and complete 15 Mandatory quests for 225 Favor, fulfil Sworn Oaths worth 275 Favor, and complete an approved Epic Quest for 100 Favor. Complete the Legacy Challenges your Path quests ask for, fulfill your Order duties, and complete the final review."})
});
