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
