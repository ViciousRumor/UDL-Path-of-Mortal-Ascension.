# The Black Ledger 0.3.1

This pilot supports the standard Initiate and Squire Path. Its quest catalog (`UDLBlackLedger/Catalog.lua`) matches the mandatory and elective quests in `editions/data.json`; `tests/addon.test.cjs` keeps them in step. It uses the existing manual Council JSON formats, so its petitions can be pasted into the **Receive a record** box on any working site.

0.3.1 changes one objective of UDL-I-0012 to the site's current wording. 0.3.0 was recovered from the December 10 development conversation on December 11, 2026.

## Install

Close World of Warcraft: Forever. Copy the `UDLBlackLedger` folder into the `Interface/AddOns/` directory for the Forever client you launch. If you are upgrading, update the existing addon folder and keep your SavedVariables. Check that the AddOns menu lists The Black Ledger, log into the character named on your approved Path, and type `/blackledger`.

## Set up automatic imports on Windows

1. Install the update with Forever closed, then launch the game once. The new TOC registers the inbox file.
2. In the installed addon folder, double-click `Start-Inbox.cmd` and leave its window open. It opens **Documents → Black Ledger Inbox**. It only stages files locally.
3. Save an approved Council Path or single deed judgment as UTF-8 `.json` in that folder. If you only have JSON text, open `Save-to-Inbox.html` from the ZIP, paste the text, and save it there. If the browser downloads it elsewhere, move it into the inbox.
4. When the watcher says **Ready**, type `/reload` in Forever. Open `/blackledger` to see the result. It imports the newest matching approval and newer deed judgments for that Path. Imports for other characters are skipped.

The watcher considers the 64 most recently modified JSON files. Keep the inbox for current records. Moving a file out of the inbox does not erase a record already imported into WoW. The watcher must be running when you add files. Keep using the existing manual export for petitions.

## Run a manual trial with the Inner Council

1. In **My Path**, paste the Council approval JSON and select **Import approved Path**. Use the character name recorded by the game for the Path.
2. In **Quest journal**, use **Previous** or **Next** to choose an assignment. Select **Prepare evidence**, enter your description and proof reference, then select **Prepare deed petition**. Copy the selected JSON and share it with the supporting proof through your private Black Ledger thread.
3. In the Sovereign Archive’s **Deed Review** form, Council can paste the petition and select **Find saved Path approval** if the matching approval is saved in that browser. Council records the decision and returns the judgment JSON.
4. In **Judgments**, paste the returned JSON and select **Import judgment**. The matching quest shows the outcome, reference, and Council feedback. If the outcome is **Revision required**, select **Update evidence** to reopen that quest’s evidence form. Confirm imported outcomes against the official guild record.

Evidence drafts stay associated with their quests while the addon is running. Copy any unsent evidence you want to retain before logging out or using `/reload`.

Path and judgment data are stored per character. Use normal logout or `/reload` to save them. The pilot treats imported JSON as manual records. It displays review results and has no Favor award action.

## Pilot coverage

The addon targets the existing Forever interface recorded in the TOC. The Lua files were checked under Lua 5.4. A simulated client exercised the card layout, saved Path loading, manual and inbox imports, petition export, and the revision workflow. Live installation, frame rendering, persistence, and the Windows watcher still need a test in the game. The pilot covers standard Initiate and Squire Paths. Epic Quest and Grand Campaign records are handled through the website.
