Read ../_bisdev/CLAUDE.md first.

## Layout (BiSGuild only)

- `BiSGuild.toc`: the load order and the only place the version lives (`## Version`). It also carries
  `## X-Curse-Project-ID` (0 until the CurseForge project exists) and `## X-CurseForge-GameVersionType`,
  which `dev/release.ps1` reads.
- `Core/Init.lua`: the house skeleton from `_bisdev/new-addon.sh` — palette per call (`ns.T`), `ns.VERSION`
  from the TOC, `ns.Print`, `BiSGuildDB` defaults, the shared BiS channel booted with its off switch saved,
  and `/bisg`, which hands straight to `ns.Say`.
- `Core/Report.lua`: what the combat log said. `BiSGuildReport` is written into `Data/Report.lua` by
  the script and loaded like any other file, so `/reload` IS the import - nothing is typed or pasted.
  Also remembers where the player's Logs folder is (asked once) and builds the PowerShell line from
  it: `Logs` and `Interface` are SIBLINGS inside the client folder, so dropping `\Logs` is the whole
  derivation and it works at any depth.
- **No fingerprint since 18 Oct 2026** (Arn: "can we get rid of the fingerprint thing and just do a
  secret powershell feature just for us"). 16-18 Oct a SHA-256 of every file was stamped, checked and
  published (stamp.ps1, manifest, Core/Build.lua, `ns.parts`); all gone - no stamp step, nothing to
  rerun. **Raiders read logs in the notebook** (`dev/BiSGuild.ipynb`, Google's computer, the reader
  fetched from our GitHub); **the PowerShell road is the officers' own** - `/bisg window|logs|script`
  still work, unlisted in `/bisg help` and on the page. `Core/Copies.lua` is only the "a guildmate runs
  a newer version" nudge now (GLOG `BUILD`, middle field always `-` so 0.1.x copies still accept it).
- **The notebook link is the check** (Arn: "the link should also go into the curseforge description
  so people can double check"): `U.NOTEBOOK` in `Core/Window.lua` is shown in the LOG tab's window and
  must equal the link on the page (`dev/cf-desc.md`) - the suite holds them equal.
- **Published only on CurseForge and GitHub** (Arn, 17 Oct) - the page says any other copy isn't ours.
- **Archived raids (18 Oct 2026)**: never deleted - `record.archived[key] = {night, t, by}`, out of
  every count and share; a copy of an archived raid is refused (`S.ArchivedAs`) and counts as held
  (`X.HaveRaid`). Later decision wins (`t`; `record.restored[key]`). An officer's archive/restore goes
  out as GLOG `ARCH` (key + check number, so a copy keyed a day off finds it); an officer who hears a
  HAVE2 offering a raid it archived re-sends ARCH once a session. The list: `U.ShowRaids`.
- `Core/Window.lua`: three windows. The RAIDS list (`U.ShowRaids`, from the paste window). The PASTE window (`U.ShowPaste`, the LOG tab, `/bisg paste`): the
  notebook's link, the box, Import and its progress bar. The officers' SCRIPT window (`U.Show`,
  `/bisg window`): a terminal on purpose (Arn: "the more we make it look like a powershell window the
  better") - PowerShell's own `#012456`, Arial Narrow, a `PS>` prompt, a cursor blinking at 2 Hz.
- **Nothing is collected in game.** The addon used to count boss kills and who was standing there;
  that was a second source of truth against the combat log, and when two disagree the one people
  believe is the one on the website (Arn, 5 Oct: "we can get rid of the attendence and consume check
  lets do logs for that"). `dev/logreport.py` and `Tools/logreport.ps1` read the log instead - one
  line at a time, so 110 MB costs seconds and not memory, and with `FileShare.ReadWrite` so it works
  while WoW still has the file open. Which auras count is DATA (`dev/consumables.txt`), never a rule
  in the code: the buff does not carry its item's name.
- `Core/Say.lua`: the slash commands. Bare `/bisg` opens the window; `report`, `logs <path>` and
  `script` are the rest, and anything unrecognised is the report, because there is nothing else it
  could mean now.
- **Forever 1.0 (7 Nov 2026), quiet start**: `ns.Settle()` (Core/Init.lua, at ADDON_LOADED, before the defaults)
  says new or existing - no table, or only the one our own `db()` made (`ns.madeHere`), is NEW. `ns.Forever10`
  writes `ns.QUIET` (logins, versionNote = false; mapDots left with the dots, 7 Dec) into a new install, or FREEZES an existing save
  (logins/mapDots were read `~= false`: written as what they showed; versionNote = true), then stamps `forever10`.
  Never twice. No per-character mirror here, so a lost save reads as new (quiet).
- `Core/Options.lua` (`ns.Opt`): the options window (BiSTheme's kit, `BiSGuildOptions`) and the BiS> Guild page
  (`O.Register` at PLAYER_LOGIN, `status()` = "logins - note"). Every switch and its slash command share one
  setter (`O.SetLogins/SetNote/SetComm`; SetShare and its row went with LibBiSComm minor 22, 7 Dec). `/bisg options` opens the options WINDOW (8 Nov, like the family's right-click); the page is Esc > Options > AddOns.
  The page never takes the options window in (Arn: "dont just shrink remake them all"). **Since 8 Nov it is the
  kit's dashboard** (`T.Dashboard`, Settings minor 3 - the family rule): `build`/`refresh`, no `window`. Its sections
  (`O.Entries`, made from the window's own `O.Rows()` - a section's switch IS its row's get/set): the terminal (no
  switch, "open the terminal", `/bisg`), login pop-up, the BiS channel (no rows under it since 7 Dec), version
  note. `O.Model().onChange` repaints the options window when it is open. **No minimap button** - never had one, so no
  right-click to fix; `/bisg` and the BiS> page are the doors.
- `Core/GuildTab.lua` (`ns.GT`, 3 Dec 2026): the terminal as a BiS tab of the game's guild window (J = CommunitiesFrame,
  814 x 426). Arn picked "A, with a switch for C": the tab under the window's last SHOWN side tab (copies that tab's own
  anchor step), the panel over the window's inside (`GT.INSET_*`) holding a DOCKED terminal (`K.Make(nil, panel, W, H, true)`:
  no prompt, drag, X or EscKeys; cached per size in `GT.terms`). `db.guildTab` (on), `db.tabGrow` (off: out of a fight the
  window grows to K.W x K.H + insets, back on leaving; shrink waits for PLAYER_REGEN_ENABLED), `db.tabOpen` (the window
  reopens on our tab). HookScript only (their tabs' OnClick/OnShow/OnHide, the window's OnShow/OnHide); Blizzard keys read
  with rawget, sizes through `plain()` (secret in instances -> the probe's 814 x 426). `K.frame` = the terminal in use;
  `K.Show` asks `K.Docked()` first; `K.Hide` docked = `K.Undock` (HideUIPanel out of a fight). The terminal lays out from
  its W x H: `K.FitGrid` (rows that fit above `panel.reserve`, columns shrunk in proportion), `K.Lines`, and the right-hand
  lists keep their full-size widths (the left side gives). At full size every list keeps all its rows (the suite holds it).
- **LOOK B (22 Dec 2026)**: `Core/Look.lua` (`ns.Look` = LK) draws the parts, `K.Make` places them: the banner
  (`LK.Banner` / `LK.PaintBanner(f, event, signed)`, called from `K.PaintGlance`; 84 tall at H >= 500, else 48), word
  pills (`K.PlaceKeys`: each as wide as its word, centred), then the BiS> line with the status beside it, then the pages
  (`f.bodyH`). `K.W x K.H` = 920 x 643 (was 860 x 601). Round corners = `LK.Round` / `LK.Card` / `K.Pop(b, radius)`,
  BiSTheme's D.Rounded copied (the deck kit is not embedded here). Numbers roll with BiSTheme's `Motion.lua` (embedded);
  `LK.Beat` does nothing while none rolls. Paintings: `Media/Banners/<name>.blp` 8:1 by `dev/bannerstrip.py`, picked by
  the raid's name in `LK.PICTURE`, `LK.ANY` for one without. A word on a frame lies UNDER its child frames: put it on
  the child. `Core/SettingsTab.lua` = the SETTINGS page, cards made from `O.Sections()` (the options window's rows).
- **SIX TABS, THE COUNCIL WEB PAGE'S LAYOUT (23 Dec 2026)**: RAIDERS RAIDS LOOT SIMS ROSTER SETTINGS. `K.SUBS` / `K.TAB_OF` /
  `K.PlaceSubs` = the two words at the right end of the BiS> line (NIGHTS|BOSSES, HISTORY|NEW GEAR, SIGN-UPS|RECRUITS, and
  THEIR RAIDS|ARMORY on a raider); page names (`K.page`) did not change. `Core/Team.lua` (`ns.Team` = TM): `TM.Read()` says the
  source - "council" (officers, `ns.Raids.Council()`), "bot" (counted from the raid nights: `TM.FromNights`, checked equal to the
  council's own numbers on real data), "own" (the combat log) - and `TM.MODES` its columns; one table frame per source, built when
  first shown (`page:Table(mode)`). `TM.by` is RAIDERS' sort; `K.sort` / `K.Rows` stay for the phone. Stars: `ns.Books().stars`.
  `K.PaintPerson` = a raider the bot knows (K.page is still "raider"; `TM.card` picks raids or armory; `TM.BotCard` feeds the old
  card). `Core/Bosses.lua`: `K.BossPages()` = the bot's nights else `S.Bosses()`. `LX.Awards()` = council list + ledger, the same
  award once. `TM.Zone` = a cell with its own tooltip. ANYTHING new from Data/Council.lua goes through `ns.Raids.Council()`; the
  suite walks every page as a non-officer looking for the council's words.
- `Core/Sheets.lua` (`ns.Sheets` = SH, 23 Dec 2026): the RCE sheets (CLA, RPB) of the night picked on RAIDS, pages "cla" / "rpb" (one
  frame, `f.pages.sheets`) and `SH.Big` (own window). Data/Sheets.lua (`BiSGuildSheets` v1) = FINISHED tables only, written on
  the bot's box by `dev/sheetpack.py` (shape in its header; `python dev/test_sheetpack.py`, NOT in check.sh) - RCE's script code is
  private and never comes into this repo; the credit line (`SH.CREDIT`) stays on the page. NOT copied into the book, not on the
  wire (~440 parts a raid): no file, no words. `SH.For(night)` = by report code, then by raid. `SH.Open` unpacks one sheet
  (C_EncodingUtil base64 / zlib / JSON, UNTESTED LIVE) and keeps only that one. `SH.Draw` = four clipped pieces (corner, top, left,
  moving), pooled cells for what is on show, scrolling by whole rows and columns; in the tab the near-empty staying columns are
  folded (`o.slim`, `SH.Edges`). OnUpdate only during a drag.
- `Core/Sims.lua` (`ns.Sims` = SM, 7 Dec 2026): loot council's SIMS tab (`K.PlaceKeys` shows it only while
  `db.sims == true`, off by default, `/bisg sims on|off`). The page: the item (`SM.item`, the last
  GEAR item tooltip seen while the page shows, else `SM.SAMPLE_ITEM`), BEST DPS / BEST RAID DPS number boxes, every raider ranked
  (`SM.Rank`: score = `SM.WEIGHTS` x four 0..1 parts - sim gain / best, nights, consumes less a quarter per missing enchant, gear gap;
  a raider who `has` it from a pug is last and never scored). The tooltip: ONE hook at PLAYER_LOGIN (`SM.Hook`:
  `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)`, `data.id`, else GameTooltip OnTooltipSetItem), gated by
  `SM.Showing()` first - off or page closed = no lines (the suite holds a closed-page tooltip to <= 4 calls). Numbers: `BiSGuildSims`
  v1 (shape in the file's header; Data/Sims.lua from the box, the AI Generated chat's job), else TEST NUMBERS (`SM.TEST_RAID`, `SM.Hash` per
  name+item, said in the status line and every tooltip). With box numbers in a group, only raiders in your group are ranked (`SM.InRaid`).
  THE FILE IS AN IMPORT (`SM.Import`): Data/Sims.lua (placeholder in the repo, listed in the TOC) is wiped by every deploy and
  CurseForge update, so a valid newer `BiSGuildSims` goes into the guild's book (`ns.Books().sims`) once a session and
  `SM.Data()` reads the book. Sharing on Share's MOD "GLOG": SHAVE `<at>.<check>` (in `X.Announce`, officers), SWANT `<at>`,
  SIMS `<at>|<check>|i|n|<part>` (`SM.Encode`/`SM.Decode`, sorted text, `SM.Check` over it; officers believed; newest `at`
  wins whole; `SM.Pump` sends one part per `SM.PUMP_GAP` only out of a fight and with Share's queue empty). 25 raiders x 40
  items = 65 parts (`SM.MAX_PARTS` 100). HEALERS (22 Dec): a raider with `score = "heal"` has healing power points, not DPS
  (`SM.IsHeal`, `SM.Unit` = "healing"); `SM.Rank` scores each kind against its own best and returns the best healer 5th; the
  left box reads BEST HEALING only when no DPS raider has numbers; healers never count for the most raid DPS. On the wire
  the healer names ride as a `#H` tail just before `#U` (1.4.0 and 1.5.0 decoders still take the copy - the suite runs both).
- `Core/Council.lua` (`ns.Council` = CN, 10 Dec 2026): the Shift box on RCLootCouncil's voting frame. ONE post-hook,
  `hooksecurefunc(RCVotingFrame, "UpdateMoreInfo", ...)` (the module from `RCLootCouncil:GetModule("RCVotingFrame", true)`, at
  PLAYER_LOGIN / ADDON_LOADED RCLootCouncil): RCLC calls it with (realrow, data) on row hover and bare on leave, so `CN.hover` is the
  row's name; MODIFIER_STATE_CHANGED re-asks. Shown only with Shift, `CN.On()` (`db.council`, nil = officers on), RCLC's
  `isCouncil`/`isMasterLooter`, its frame shown. Item = `GetLootTable()[GetCurrentSession()].link`; ranked among candidates whose
  `response` is a number or AWARDED, best gain of those asking. Our own tooltip `BiSGuildCouncilTip` under RCLC's `frame.moreInfo`
  (else beside the frame) - RCLC's own tooltips untouched. Lines = `CN.Lines` (look C, Arn's pick). Consumes: `SM.ConsPart` with
  each officer's `db.consW` (`SM.CONS_W` 100/60/30, steppers in the options' "loot council" section); the box's optional
  `use = {flask, elixir, pot}` shares ride the wire as a `#U` tail that 1.4.0's decoder ignores (the suite runs its pattern).
  Plus a "Wowhead" line on every box (`CN.Wowhead`, 13 Dec, Arn): `Data/WowheadBiS.lua`, WRITTEN by `python dev/wowhead_bis.py`
  (all 27 Forever BiS gear guides' tables, 1 BiS .. 4 option; re-run when the guides change), specs narrowed by RCLC's
  candidate.role. `/bisg council why` (`CN.Why`) prints every gate + where the box was drawn and what hid it.
- `Core/BisCheck.lua` (`ns.BisCheck` = BC, 22 Dec 2026): YES / NO / ? on RCLC's "BiS" answers, the short hover box and
  the strip of raiders it is really BiS for. `BC.Verdict` = Wowhead guide (specs from the Armory card) or the raider's
  sims; NO only from a source that knows the raids, else "?". Post-hooks vf.Update (find the table) and st.Refresh (one
  queued repaint); our own regions on its cells. `CN.Scored` is the ONE scorer for the Shift box and the strip. Refresh
  the guides with `python dev/wowhead_bis.py` before a raid week. Same switch as the Shift box.
- `Core/Raids.lua` (`ns.Raids` = RD, 17 Dec 2026, step 2 of `../handoff-raidpages-to-bisguild.md`): the guild bot's raid pages
  in the game. Data/Raids.lua (`BiSGuildRaids` v1: phases, mvp, nights, armory, trees) and Data/Council.lua
  (`BiSGuildCouncil` v1), written by aigen raid_lua.py and copied by BiSBox step 0c (shapes: `../handoff-raids-lua.md`);
  repo copies are placeholders, both TOC-listed. THE FILES ARE AN IMPORT like SM.Import: `RD.Import` / `RD.ImportCouncil`
  into `ns.Books().raids` / `.council`, newer `at` wins whole, a file naming another `guild` is refused. COUNCIL = OFFICERS
  ONLY: imported only once the roster says this character is an officer (`Officer()` nil = wait for GUILD_ROSTER_UPDATE),
  `RD.Council()` answers nil for anyone not an officer NOW, and it never goes on the wire (GUILD reaches every member;
  officer-to-officer needs a LibBiSComm whisper road - later). The raider part goes out on GLOG: RHAVE `<at>.<nights>`
  (X.Announce), RWANT `<at>|<checks held>`, RPART `<at>|<H|N><check>|i|n|<part>`; the unit is a NIGHT (check =
  `RD.Check(RD.Pack(night))`), the head carries phases + mvp + the night check list; `RD.TryAssemble` builds the new copy
  from pool + held nights (armory/trees kept, not shared). `RD.Pack`/`RD.Unpack`: sorted-key ASCII text (bytes outside
  space..~ and % as %XX), read by a parser, never loadstring. `RD.Pump` sends one part per 2.5 s, out of a fight, after
  Share's and the sims' queues. The bot's 5 nights = ~534 parts (~22 min once), a new night ~43 parts. `/bisg raids`.
- `Core/RaidsTab.lua` (`ns.RaidsTab` = RT, 17 Dec 2026, step 3): the terminal's RAIDS tab (after LOOT; eight keys with SIMS
  on narrow to `K.TAB_W8` 56 and 10 pt words). Arn picked look B ("Nights and MVP in a left column like loot"): left rail =
  PHASE MVP box (`RT.Mvp`: board top 3, `wk N/M` from mvp.from/ends) + NIGHTS cards (`RT.CARD_H`, wheel = `RT.view.railOff`);
  right = six tiles (`RT.Tiles`, each with the page's tooltip lines), the awards line, a pill per pull (`RT.PILLS`, the last
  holds "+N more"), and the RAIDERS grid: PARSE boxes are one texture per row centred on the PARSE cell, all one size (lined
  up - Arn asked twice), parse colour = the client's ITEM_QUALITY_COLORS by WCL band (`RT.ParseRGB`); sort buttons +
  clickable heads (`RT.view.by`); a row click opens `RT.Detail` lines under it (`row.wide`). Two sources, one look
  (`RT.Source`): the bot's `ns.Raids.Data()`, else the guild's own Store record (`RT.FromRecord`, converted per night on show,
  cached on the record table) - bot-only numbers read "-", said once on the status line. "night <date>" typed /
  `/bisg night <date>` (`RT.PickDay`). `RD.OnChange` repaints only while the tab shows. One repaint ~11 client calls.
- `Core/LootTab.lua` (`ns.LootTab` = LX, 11 Dec 2026): the terminal's LOOT tab, where LOG was (the paste window is RAIDERS'
  IMPORT LOG button, `pr.importLog`, and still `/bisg paste` and a typed "log"). Arn picked look C (by night and boss), RCLC +
  share, everyone sees it. `LX.ImportRC` reads RCLootCouncil's own `RCLootCouncil:GetHistoryDB()` (only the ML's/council's PCs
  have history) into this guild's ledger (Core/Loot.lua, LibBiSLedger) as kind "award", by "rclc", `ref` = RCLC's award id -
  at login (+12 s) and once per opening of the tab (`LX._readThisOpen`, reset in K.Go). `LX.Nights` groups awards by night
  (local date of t less `LX.NIGHT_SHIFT` 6 h, + raid) and boss; the same ref from two authors is one award. Sharing on GLOG:
  LHAVE `<author>=<seq>;...` (in `X.Announce`, and after an import that found new), LWANT `<author>|<from>`, LLINE
  `<author>|<seq>|i|n|<part>` (the ledger line escaped, `LX.MAX_SEND` lines per answer); officers believed, every line through
  `L:Accept`, so its sum and chain decide.
- `Core/DeckApp.lua` (`ns.DeckApp`, 22 Nov 2026): the guild on the phone (BiSTheme's deck, which comes with BiS Tools; without it
  nothing runs) - data only, `BiSTheme.Deck.Register` at PLAYER_LOGIN as `BiSGuild:app` (TONIGHT / RAIDERS / BOSSES / SETTINGS) and
  the card `BiSGuild:login` (Login's waiting list; `A.LoginSeen` = the phone's home is open, so `L.Show` steps aside). Lists kept
  `A.LOOK` s (`A.Drop` after a press). YOUR BUFFS: own auras + bags, out of a fight; flask = an item whose own spell is the buff,
  food = its spell's text names the Well Fed buff. Invites only through `I.Send` / `I.One`; `K.said` = the terminal's last line.
  Tests: `dev/deckapp.lua` (a stand-in deck that reads every part as the painter does).
- **Books keyed by the guild name alone (21 Nov 2026)**: `BiSGuildDB.guilds[ns.GuildKey()]` is `"<guild>"`, guildless
  `"-|<whole name>"` (`ns.WholeName`, GetUnitName first). It was `"<realm>|<guild>"` until Forever 1.60.1 Live Update 2
  made every realm API answer `""`/0. `ns.Fold` (once per key per session, from `ns.Books()` and `ns.FoldNow()` at
  PLAYER_LOGIN / guild updates) folds every old `"<any realm>|<guild>"` book into it field by field (`FOLD.*` in
  Init.lua; the record through Store's own `S.Put`/`S.PutGear`) and moves the originals to `BiSGuildDB.oldRealmBooks`
  (never deleted). Same-named guilds on two realms are one book now - the client cannot tell them apart.
- The terminal's right-click player menu (`K.PlayerMenu`) opens only where `IsInInstance()` reads a plain false
  (`K.OutInTheWorld`): inside an instance the game's menu breaks on secret frame rects.
- `Libs/`: embedded `BiSTheme/Console.lua`, `Options.lua` (since 1.0.0), `Settings.lua` and `LibBiSComm-1.0` —
  copies, see `../_bisdev/CLAUDE.md`.
  Since 16 Oct also three THIRD-PARTY libs, BiS Tools' copies byte for byte (the suite checks):
  `LibStub`, `CallbackHandler-1.0`, `HereBeDragons` (BSD) - sources and commits in
  `Libs/THIRD-PARTY.txt`. Never edit them. The suites compile HereBeDragons but never run it (it drives
  the client's map engine); `dev/tests.lua` swaps in a strict pins stand-in.
- `Core/Store.lua`, `Core/Share.lua`: the guild's record (`BiSGuildDB.record`) and its sharing over
  LibBiSComm GUILD ("GLOG", officers believed). **Since 17 Oct a night is ONE RAID** (`dev/NIGHTS.md`):
  key `"YYYY-MM-DD <instance>"` (`-2` for a second raid of it that date), holding every pull (UTC time,
  encounter, who with which consumables as flags, deaths, potions); the totals are DERIVED
  (`S.Derive`, the same rule as `logreport.py` `derive` and the .ps1). Two officers' copies MERGE pull
  by pull (`S.SameRaid`, `S.Merge`); sharing is HAVE2/WANT2/NIGHT2. Whole-date nights from before stay
  (old HAVE/WANT/NIGHT) and never sit beside raids of their date. Show a key with `S.Label` /
  `S.DateOf`, never raw. **`dev/test_logreport.py` is NOT in check.sh** - run it by hand after any
  reader or Store change (it was broken 16-17 Oct and nobody saw): `python dev/test_logreport.py`. `Core/Terminal.lua`: the raider
  terminal (its WHERE map page was retired 7 Dec 2026, Arn: "people have map addons already" - gone with `Core/Where.lua`). The world-map RADAR TRACKS (`Core/Pins.lua`, `/bisg dots`, HereBeDragons) went the same day: "open maps already does that". `BiSGuildAPI.MapDots()` stays and always answers false, "off".
- `dev/tests.lua`: headless suite on `dev/kit.lua` (Nebbinator's strict harness, verbatim). Loads the TOC's
  files in order, fails on any global not in `ALLOWED`. `dev/theme.lua`: the palette law.
- `dev/release.ps1`: zip + CurseForge upload (normally GitHub runs it on a tag — see
  `../_bisdev/docs/playbook.md`).
- `.github/workflows/check.yml` (every push/PR) and `release.yml` (tag = release, PR = dry run).
