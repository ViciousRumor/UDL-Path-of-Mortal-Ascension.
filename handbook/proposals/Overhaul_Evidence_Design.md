# The Black Ledger overhaul: the evidence design

Written December 20, 2026, after stage 1 (Take stock). The chat session reviews this. No evidence screen is redrawn before the owner has seen it. Mockups of the Path screens come from the chat session.

This document covers the evidence system end to end: how a member proves a deed, how Inner Council judges it, and how Favor is authorized. It changes where things sit and how many steps they take. It adds no feature, no record, no currency and no rule.

## 1. What does not change

- No evidence. No verification. No Favor.
- Humans verify, judge and authorize. The addon never awards Favor.
- A capture is not verification. A match is not verification. A witness answer is not verification.
- Approvals take three seals: the Arch Lich and two Officers.
- Every record keeps the format the websites read: udl.deed-petition, udl.deed-review, udl.favor-credit, udl.knight-examination, udl.witness-query, udl.witness-answer, and the Campaign and Epic records.
- Every saved table keeps its name and its content: db.proofs, db.evidenceCodes, db.sentPetitions, db.sentAt, db.judgments, db.judgmentRecords, db.credits, db.petitions, db.examinations, db.witness.
- No combat log. The game log holds only what the game reports to the member's own addon.
- Guild messages are held inside instances. Evidence sent there leaves when the member steps out.

## 2. The system today

### The chain

| Step | Who | Record | Where today |
|---|---|---|---|
| 1. Do the deed | Member | Game log entry (Observer.lua) | Quest journal, My Path tracker |
| 2. Capture proof | Member | db.proofs, a screenshot file | Capture Proof button, Proof tracker, auto capture |
| 3. Upload the screenshot | Member | Outside the game | The guild's proof channel, posted by hand (owner, Decide row 146) |
| 4. Write and send evidence | Member | udl.deed-petition | Deed evidence |
| 5. Examine (advice only) | Knights | udl.knight-examination | Examinations |
| 6. Ask witnesses | Inner Council | udl.witness-query, udl.witness-answer | Deeds |
| 7. Judge | Inner Council | udl.deed-review | Deeds |
| 8. Seal a Verified judgment | Arch Lich and two Officers | Seals on the judgment | Seals |
| 9. Authorize Favor | Inner Council | udl.favor-credit | Deeds |
| 10. Seal the Favor | Arch Lich and two Officers | Seals on the credit | Seals |
| 11. Read the answer | Member | db.judgments, db.credits | Judgments, Favor ledger |

Campaign Deeds follow the same chain with an assignment in front and witness testimony in the middle. The Epic Quest follows it with six chapters in front.

### The parts that tie evidence to the truth

- Proof stamp: quest, branch, character, rank, date and time, shown while the screenshot is taken. The file name is kept so Inner Council can match the upload.
- Evidence code: a short code for one deed. The member says it in /say and screenshots it.
- Game log: what the game reported, with the guildmates in the group. Attached to the evidence by a button.
- Matched proof: a line under a log entry when guildmates' addons recorded the same kill or boss.
- Witnesses: Inner Council asks the named guildmates' addons. Each answers from its own log.
- Attendance: an event a Knight or Inner Council member took attendance for, cited by a button.
- Integrity checks: duplicates, missing code, weak witnesses, and the witness rule. Warnings only.
- Witness rule: evidence that names guildmates needs a Knight's or Inner Council's confirmation before it can be Verified.

### What a member does today for one deed

1. Open Quest journal and select the quest.
2. Select Capture Proof.
3. Open Deed evidence.
4. Select Say code, then take a second screenshot with the code in chat.
5. Type the description.
6. Select Attach game log.
7. Select Cite attendance, once for each event.
8. Select Send evidence.
9. Upload the screenshots outside the game.
10. Open Judgments to read the answer.
11. On Revision required, select Update evidence, which goes back to Deed evidence.
12. Open Favor ledger to see that the Favor is authorized.

Three screens, two screenshots and eight selections. Two boxes on these screens (Petition to copy, Paste the judgment) serve the website route and sit in front of every member who never uses it.

### What Inner Council does today for one deed

1. Open Deeds. Step with Previous and Next to the deed. There is no list.
2. Read one long text: quest, objectives, evidence, witnesses, examinations, integrity checks.
3. Select Ask witnesses and come back later.
4. Cycle the Judgment button to the outcome, type the reference and the notes, select Send judgment.
5. Two more council members open Seals and seal it.
6. Come back to Deeds, find the deed again, type a second reference, select Authorize Favor.
7. Two more council members open Seals and seal that.
8. Campaign Deeds repeat all of this on a second screen.

## 3. Where it falls short

Measured against the eight tests of the overhaul.

| Test | Today | Finding |
|---|---|---|
| First minute | A new Initiate sees Quest journal, Deed evidence, Judgments and Favor ledger and cannot tell which comes first | The member's line (plan, track, prove, send, read the judgment) is spread over four screens |
| Three clicks | Sending one deed takes eight selections across three screens | Too many |
| One line | The deed's state is told in four places in four wordings | One state line is needed |
| No dead ends | Proof saved ends at a tracker line with a Done button. Judgment received ends at a chat line | Each should open the deed |
| One way | Two ways tie a screenshot to a deed (stamp, code). Two screens judge (Deeds, Campaign Deeds). Two routes send (courier, copy and paste) | One of each in front, the other folded away |
| Off switch | Auto capture and matched proof have switches | Holds |
| Undo | Evidence can be sent again until it is Verified. A typed description is lost at logout | The draft should be kept |
| Quiet | Holds for members. Inner Council gets no single count of what waits | One count on the Council tab |

## 4. The design

### 4.1 One deed, one page, one state

Every deed on a Path has exactly one state. The same eight words are used everywhere: the Path map, Quest journal, the deed page, the My Path tracker, Favor ledger and the splash.

| State | Meaning | Comes from | The member's next step |
|---|---|---|---|
| Open | Nothing sent | No petition, no proof | Capture Proof |
| Proof taken | A capture is saved | db.proofs | Send evidence |
| Sent | Inner Council has it | db.sentPetitions | Wait |
| Revision asked | Inner Council wants more | Judgment: Revision required | Update evidence |
| Rejected | Inner Council refused it | Judgment: Rejected | Read the notes |
| Verified | Judged true, Favor not yet authorized | Judgment: Verified, no credit | Wait |
| Favor authorized | Done | db.credits | None |
| Closed | The Bone Tree row is not open yet | G.gateFor | Finish the row below |

Each state has one color and one chip. The chip is a pill in the Rounded look. No state is invented: every one is read from a record that exists today.

### 4.2 The member's screen: Deed evidence

Deed evidence and Judgments become one screen, as the inventory records. Its key stays evidence.

Left, the list:
- Every deed on the Path, in Path order, one row each: name, Favor, state chip.
- Three filters above it: Needs you, Waiting, Done. Needs you is the default. It holds Open, Proof taken and Revision asked.
- The one search of the frame finds a deed by name.

Right, the deed page, top to bottom:
1. Name, kind (Mandatory or Sworn Oath), Favor, state chip.
2. One line: what to do next. "Capture proof, then send it." "Inner Council has it." "Inner Council asks for more: read the notes below."
3. What to do: the objectives and the progress line.
4. What counts: the handbook's evidence line for the quest.
5. Proof: each capture with its time, file name and status. One Capture Proof button.
6. Your words: one box. The draft is kept until it is sent.
7. Added by the addon: the game log lines, matched lines and attendance for this deed, each with a tick. All are ticked. Send includes the ticked ones.
8. The answer: the judgment, its reference, Council feedback, and the Favor once authorized. Empty until Inner Council answers.
9. By hand: one closed fold with Petition to copy and Paste a judgment, for the website route.

One main button, bottom right, crimson with the gold edge. Its label follows the state:

| State | Main button |
|---|---|
| Open | Capture Proof |
| Proof taken | Send evidence |
| Sent | Send again (plain, not crimson) |
| Revision asked | Send evidence |
| Rejected, Verified, Favor authorized, Closed | None |

Send evidence without a capture still works. The line above the button says a deed without proof is likely to come back.

### 4.3 What the steps become

| Today | After |
|---|---|
| Select the quest in Quest journal, then open Deed evidence | Select the deed anywhere (Path map, Quest journal, tracker, splash). It opens the deed page |
| Capture Proof, then Say code and a second screenshot | Capture Proof. The stamp carries the evidence code. One screenshot |
| Attach game log | Attached at send, ticked by default |
| Cite attendance, once for each event | Listed under Added by the addon, ticked by default |
| Open Judgments | The answer is on the deed page |
| Update evidence | The main button |
| Open Favor ledger to see the Favor | The state chip says Favor authorized. Favor ledger stays as the totals screen |

One deed: select it, Capture Proof, type, Send evidence. Three selections and one screenshot, on one screen.

Say code stays as a small button beside the code, for a screenshot taken without the stamp.

### 4.4 The Proof tracker and the alerts

- The Proof tracker keeps its three faces: the stamp, Proof saved, and did not save.
- The stamp adds one line: the evidence code.
- Proof saved gets the button Open deed in place of Done. It opens the deed page with the capture listed.
- A judgment that arrives raises one alert, Deed judged. Selecting it opens the deed page. It follows the alert center's settings.
- The My Path tracker shows the state chip of each tracked deed.

### 4.5 Inner Council's screen: Deeds

Deeds and Campaign Deeds become one screen, as the inventory records. Its key stays deeds.

Left, the queue:
- Every deed waiting on Inner Council, oldest first: member, deed, kind (Deed or Campaign), one chip.
- Chips: New, Witnesses asked, Witness rule not met, Ready to judge, Awaiting seals, Verified: Favor waits.
- Filters: Waiting on me, Awaiting seals, Judged.
- One count on the Council tab: deeds waiting on me.

Right, the deed page, in the order a judge reads:
1. Who, deed, kind, Favor. Approved Path on file, or the warning that it is not.
2. The objectives.
3. The member's words.
4. Proof: each capture's time and file name, to match against the upload. The evidence code.
5. Game log: each line with its witnesses (confirmed, did not log it, not yet answered) and its matched guildmates.
6. Knight examinations. Advice only.
7. Integrity checks. The witness rule first, in red when not met.
8. The judgment: three outcome buttons side by side (Verified, Revision required, Rejected), the Black Ledger reference, the notes.
9. Seal progress once proposed: who sealed, who is awaited.

One main button follows the deed:

| Deed is | Main button | Second button |
|---|---|---|
| New, with unanswered witnesses | Ask witnesses | Send judgment |
| Ready to judge | Send judgment | None |
| Awaiting seals | None. The page shows who is awaited | None |
| Verified, Favor not authorized | Authorize Favor | None |

Sealing stays on the Seals screen. It is the one place to seal. The deed page only shows progress.

A Campaign Deed shows the assignment in part 1 and the witness testimony in part 5. Nothing else differs.

### 4.6 Knights

Examinations stays on the Order tab (Order Examinations, as the inventory records). It takes the same deed page, parts 1 to 7, with the examination form in part 8. A Knight advises. Inner Council judges.

### 4.7 The Epic Quest

Epic Quest and Epic Trials stay their own screens. The final offering and its judgment use the same deed page parts and the same eight states. No record changes.

## 5. Saved data

- No record format changes. The websites read every record as before.
- No saved table is renamed or dropped.
- Read marks of Judgments move to Deed evidence once, as the inventory records.
- One addition to saved data: the typed draft of a deed is kept in db.evidenceDrafts until it is sent. Today it lives until logout. This is the Undo test, not a feature.
- The ticks under Added by the addon are not saved. They start ticked each time.

## 6. Forever checks

| Check | Fallback |
|---|---|
| The game answers a screenshot with SCREENSHOT_SUCCEEDED or SCREENSHOT_FAILED | No answer in five seconds counts as not saved. Nothing is recorded as proof. Built today |
| The game offers Screenshot | Capture Proof says the game does not offer screenshots here. Send evidence still works. Built today |
| Guild messages leave inside an instance | The courier holds the evidence and sends it outside. The state reads Sent once it has left. Built today |

Each keeps its line in /blackledger check.

## 7. The eight tests, after

| Test | After |
|---|---|
| First minute | One screen, one list, one crimson button that names the next step |
| Three clicks | Select the deed, Capture Proof, Send evidence |
| One line | The line under the name says what to do next. The chip says the state |
| No dead ends | Proof saved opens the deed. Deed judged opens the deed. Revision asked puts Send evidence under the notes |
| One way | One screenshot ties to the deed. One screen judges. One place seals. The website route is folded |
| Off switch | Auto capture, matched proof, the Proof tracker and the Deed judged alert each keep a switch |
| Undo | The draft is kept. Evidence can be sent again until Verified, as today |
| Quiet | One alert for the member (Deed judged). One count for Inner Council |

## 8. Build order

Nothing here is built before the owner has seen the mockups.

1. Stage 2, Lay the frame: the list and page shape, the state chip, the one main button. No screen changes what it shows.
2. Stage 4, the Path tab version: Deed evidence with Judgments merged, the eight states on every Path screen, the code on the stamp, the kept draft.
3. Stage 4, the Order tab version: Examinations on the deed page.
4. Stage 4, the Council tab version: Deeds with Campaign Deeds merged, the queue and its count.

Each version keeps the old screens' tests passing against the new screen, and adds a /bl test line that fills the list with one deed in each state.

## 9. Questions for the owner

Each has one suggested pick. None is built until answered.

| # | Question | Answers | Suggested |
|---|---|---|---|
| 1 | The evidence code and the proof stamp both tie a screenshot to a deed | Put the code on the stamp, keep Say code as a small button. Keep both as they are | Put the code on the stamp |
| 2 | The game log is attached by a button today | Attach it at send, ticked, the member may untick. Keep the button | Attach it at send |
| 3 | The website route (Petition to copy, Paste a judgment) | Fold it closed on the deed page. Leave it open. Remove it | Fold it closed |
| 4 | A Verified deed takes two rounds of seals: the judgment, then the Favor. The Favor amount is fixed by the catalog | Keep two rounds. One round seals both records together | Keep two rounds until the owner rules. This is guild policy |
| 5 | Sent with no capture | Allow it with a warning line. Refuse it | Allow it with a warning line |
| 6 | The eight state words: Open, Proof taken, Sent, Revision asked, Rejected, Verified, Favor authorized, Closed | Use these. Change them | Use these |
