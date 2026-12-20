# Glossary

Domain terms used in Caffinator's code, docs and UI.

**Cup**: 30 minutes of keeping the Mac awake. Brewing a cup adds one on top of the time left.
A session holds at most 16 cups (8 hours).

**Brew session**: the time from the first cup until it runs out or is poured out. Modelled by
`BrewSession`, a plain value that takes the current time as an argument, so it never reads a
clock itself.

**Reading**: what a brew session looks like at one moment: time left, cups, carafe fill, whether
another cup fits. It counts in whole minutes, rounded up, so it changes at most once a minute.

**Time left**: whole minutes until the session runs out, rounded up. The countdown and the cup
count both come from it, so they never disagree.

**Carafe fill**: how full the carafe looks in the drawings, from 0 to 1. Eight cups fill it.

**Pour out**: end the brew session right away.

**Keep Awake flag**: one `caffeinate` assertion the user can switch on or off: display (`-d`),
system idle sleep (`-i`), hard disk (`-m`), system sleep while plugged in (`-s`), or declare the
user active (`-u`).

**Keep Awake settings**: the flags the user picked, saved between launches. At least one is always
on, and they always come out in the same order. Modelled by `KeepAwakeSettings`; the titles and
icons shown for each flag live with the view.

**Lid-closed mode**: keeping the Mac awake with the lid closed while brewing, by holding
`pmset disablesleep`. Off by default; turned on with **Lid Closed → Stay Awake**. Asks for the
admin password once per brew session.

**Battery limit**: with the lid closed on battery, the Mac sleeps after 15 minutes. On by
default; turning it off needs the Thermal and Bag Warning confirmed. Plugged in, there is no
limit: the Mac stays awake with the lid closed until the brew session ends. Modelled by
`LidWatch` (the rule) and `LidSettings` (the two switches).

**Sleep guard**: what holds `disablesleep` for a brew session: a small root script that turns
sleep back on when the session ends or the app goes away. `SleepGuard` is the seam.

**Leftover**: sleep still disabled by a lid-closed session that never finished, for example
after a restart mid-brew. Caffinator looks for it at launch and offers to turn sleep back on.

