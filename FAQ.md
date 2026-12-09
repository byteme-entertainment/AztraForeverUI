# FAQ

**Which game version does it need?**
WoW TBC Classic **2.5.3 (build 42328)**. It was made for the Crusader-Storm server. Other builds are not supported.

**How do I install or update it?**
Copy the `AztraForeverUI` folder into `World of Warcraft\_classic_\Interface\AddOns\` and restart the game. To update, delete the old folder first. Your settings and layouts stay in your WTF folder. More in [INSTALL.md](INSTALL.md).

**The screen looks wrong or some things overlap another addon.**
Another addon is drawing the same part (action bars, bags, unit frames, chat). Turn that addon off for the character, or open `/afui` > Compatibility and choose which one draws it. The setup window (`/afui wizard`) also lists the clashes it finds.

**I want Blizzard's own window for one thing, like the map or the bags.**
`/afui` > Windows: untick that window and use **Reload the UI to apply**.

**How do I move or resize the HUD?**
`/editmode`. Pick **Modern**, **Classic** or a layout of your own, then drag the frames.

**How do I switch between the Modern and Classic layout?**
`/afui wizard` shows both with a picture. Click one and it applies at once (not in combat, not while Edit Mode is open).

**Where is the repair button?**
It is automatic and off by default: `/afui` > Tooltips & Bags > **Repair automatically**, or tick it in the setup window. Hold Shift while opening a vendor to skip it once.

**A window is in the wrong place or off screen.**
`/afui resetwindows`.

**How do I find a setting?**
Open `/afui` and type in the search box at the top.

**Something is broken. How do I report it?**
Type `/afui bug`, copy the report with Ctrl+C and open an [issue](https://github.com/byteme-entertainment/AztraForeverUI/issues), saying what you expected and what you saw. The report has your version, client, addons and errors, and no character, realm or guild name.

**Can I use it with Questie, DBM, Details, WeakAuras...?**
Yes. `/afui compat` prints what it found and what it did about each addon.

**What is `/afui dev`?**
Tools for bug reports and for the author (audit, dump, taint). You only need them when asked.

**How do I remove it?**
Delete the `AztraForeverUI` folder. Your saved settings can stay or be deleted from `WTF\Account\<ACCOUNT>\SavedVariables`.
