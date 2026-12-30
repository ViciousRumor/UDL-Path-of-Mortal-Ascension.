# Testing The Black Ledger 0.281.0

## Automated coverage

The large panel simulation runs without GetTime, so it draws immediately and does not test frame pacing. The separate speed.lua simulation enables pacing, compares pages and trackers with full redraws after randomized events, and exercises live list updates, map pins and reopening. Run `lua5.1 tests/addon/budget.lua --timing` on the reference PC for the millisecond limits.

## Speed checks

- Open the book, try Ranks, Watch and Words, then close and reopen each one. Check the rows and buttons.
- With Speed check on, drag the book and a tracker while guildmates come online. Check that alerts arrive and the page catches up after the drop.
- Type `/bl speed` after each drag and report the frame rates, longest frame and measured addon time.

## Setup

Use this only if the owner invited you to test. Keep your assigned code private.

1. With the game closed, put the two folders **UDLBlackLedger** and **UDLBlackLedgerTest** side by side in your Forever client's AddOns folder. In Battle.net select the Forever game, open the gear menu and choose **Show in Explorer**. From `World of Warcraft\_forever_\` open **Interface**, then **AddOns**. Enable both addons on the character screen. The helper is separate from the guild download.
2. Type **/bltest**. Pick the code the owner gave you, T1 to T9. One code covers the account. Each tester needs a different code. To fix a mistake, choose **Change code** and confirm. This relabels your results.
3. Alone, out of combat, leave practice and press **Check everything**. Wait until it finishes. Sounds may play briefly and the game may stutter for a minute. Use **Copy the game** once outside and again in a dungeon, raid and battleground when safe. Each place has its own measurements.
4. Press **Start recording**, close the helper and play. A small recording mark stays visible. Recording continues after a reload or login until you press **Stop recording**. Try **Read it now** or **Show it** on checks that offer them. Use **My results** to filter the list. **Look and listen** shows one task at a time. Type **/bltest 215** to open a particular number. Choose **Looked right** only if every part worked. Pick **Something is wrong** and a reason if it failed. Skip anything you cannot verify.
5. With a guildmate, both open **With a guildmate** and press **Start**. Press **Refresh** and compare matching copies. Try starting inside an instance and leaving, or joining after another tester started. Only numbered practice messages use this channel. Press **Stop** when done. For a real shared check, both start recording and confirm the same step within 15 seconds. The helper exchanges the check number, a random action number and the time. Each tester still needs their own evidence.
6. Press **Finish**, then type **/reload** or log out. Send the owner only this file, replacing the account placeholder with your own folder.

`World of Warcraft\_forever_\WTF\Account\<account>\SavedVariables\UDLBlackLedgerTest.lua`

**Never send UDLBlackLedger.lua.** It contains private records. Leave the .bak file alone. If you cannot find the test file, use Finish and copy every numbered part in order, one per line, before reloading.
