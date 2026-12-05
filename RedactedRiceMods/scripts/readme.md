# Overview
Various Libraries to support Into the Breach mod development.

Each library has a short description of how to use it in the file.

Join the Redacted Rice discord for support, more mods, discussion and other projects: https://discord.gg/CNjTVrpN4v

Please enjoy and contact us if you run into any issues!
* RedactedRice Discord Server: https://discord.gg/CNjTVrpN4v
* ItB Discord: Das Keifer
* Email: RedactedRice@gmail.com

# Releases:

## ArtilleryArc
Current Release: 2.0.0

### 2.0.0
Released: 05/04/2026

* Brought in from Lemonymous' repo and enhanced to support two click weapons and mutli shot effects

## BoardUtils
Current Release: 1.8.2

### 1.8.2
Released: 12/4/2026

* Added several target area related functions and helpers
* Added breakGrapple fn
* Safe space checks for fire too
* Fn for getting a random safe space
* Fixed issue with cancelEffect causing sand to disapear

### 1.8.1
Released: 10/15/2026

* Crack tile helpers shared by movement skills (Shatterstep, Crusher, etc.) to better handle them
* addForcedMove accepts optional pawn id and added stale hijacked path guards that were messing up momentum logic

### 1.8.0
Released: 9/19/2026

* Added path caching for move previews and reachable tiles
* Unified terrain movement helpers with makeAllowIf and makeAllowIfHasSkill
* Added isPawnFlying and isPawnHijackedFlying helpers

### 1.7.0
Released: 7/16/2026

* Updating movement functions to work for enemies as well as players
* Added functions for finding safe tiles to spawn on

### 1.6.0
Released: 7/7/2026

* Fixing multi-lib loading appraoch

### 1.5.0
Released: 05/04/2026

* Added functions for forcing a single move and canceling an attack

### 1.4.0
Released: 05/01/2026

* Added functions for tracking pawns
* Add functions to support additive checks for allowing pawns on buildings and mountains
* Fixes to some edge cases of all terrain movement

### 1.3.0
Released: 03/30/2026

Updated to handle multiple instances/versions actually correctly

### 1.2.0
Released: 03/28/2026

* Enhanced forced movement to be more generic and work without killing the whole effect
* Added support for hijacked flying for things like amphibious skills
* Added last computed forced path for modifying & referencing for skills like momentum

### 1.1.0
Released: 01/10/2026

Initial release to keep in sync with other libs

## CustomEmitter
Current Release: 1.0.0

### 1.0.0
Released: ?

* Brough in from Lemonymous' repo. No changes

## DamageModifierLib
Current Release: 1.0.1

### 1.0.1
Released: 10/15/2026

* Fixed chaining multiple effects in one skill build

### 1.0.0
Released: 9/19/2026

* Initial release for modifying weapon SpaceDamage during skill builds and deadly checks
* Supports priority events, push/move tracking, and GetModifiedDamage helpers

## IgnoreLiquid
Current Release: 1.0.0

### 1.0.0
Released: 12/4/2026

* Initial release. Pulled out mainly from More+ Pontoons/Admiral skills

## MoveThrough
Current Release: 1.0.0

### 1.0.0
Released: 12/4/2026

* Initial release. Pulled out mostly from Star Wars squad and forced-move skills

## InGameToolTip
Current Release: 1.0.0

### 1.0.0
Released: 12/4/2026

* Initial release

## PassiveEffect
Current Release: 2.0.0

### 2.0.0
Released: 7/7/2026

* Updating to support events in addition to hooks
* Fixing multi-lib loading appraoch

### 1.4.0
Released: 03/30/2026

Updated to handle multiple instances/versions actually correctly

### 1.3.0
Released: 03/28/2026

Added a function to check if a passive is active

### 1.2.0
Released: 01/13/2026

Fixed some passive effect issues specifically with not being added correctly to the second part of the final mission

### 1.1.0
Released: 12/19/2025

Made it support multiple instances correctly

### 1.0.0
Released: ?

Initial Release.

## PawnTypeUtils
Current Release: 1.1.2

### 1.1.2
Released: 12/4/2026
* Guard missing spawn categories on custom enemy lists (e.g. final battle) instead of erroring

### 1.1.1
Released: 7/16/2026
* Reworked pawn boss check to catch more cases

### 1.1.0
Released: 03/30/2026
Made it support multiple instances correctly

### 1.0.0
Released: 03/28/2026

Initial release

## PlusHelper
Current Release: 1.0.0

### 1.0.0
Released: 10/15/2026

* Shared CPLUS+ skill group constants and helpers for pilot skill mods

## ReplaceRepair
Current Release: 3.0.1

### 3.0.1
Released: 12/4/2026

* Pulled in from Lemonymous repo
* Updated to support fn texts and supporting GetText ids for texts
* Added some nil handling for a tool tip case that would occasion fail to find the pawn

## PredictableRandom
Current Release: 1.3.1

### 1.3.1
Released: 12/4/2026

* Fixing issue where the first creation of randomizers was not repeatable

### 1.3.0
Released: 7/7/2026

* Fixing multi-lib loading appraoch

### 1.2.0
Released: 03/30/2026

Updated to handle multiple instances/versions actually correctly

### 1.1.0
Released: 12/19/2025
Made it support multiple instances correctly

### 1.0.0
Released: ?
Initial Release.

## SpaceDamageObjects
Current Release: 1.0.0

### 1.0.0
Released: ?

* Brought in from Lemonymous' repo in support of CustomEmitters. No changes

## Trait
Current Release: 3.0.2

### 3.0.2
Released: 10/15/2026

* Resolve relative icon paths against the loading mod resource path
* Reduces extra logging

### 3.0.1
Released: 04/10/2026

Fixed issue with animations not playing in preview

### 3.0.0
Released: 02/14/2026

Copied from Lemonymous and updated to handle multiple traits by appending text together and cycling through images

## TraitReplace
Current Release: 0.9.3

### 0.9.3
Released: 12/4/2026

* Added support for fns instead of strings for trait descriptions and names
* Added support for replacing vanilla icons instead of cycling them
* Added support for replacing other custom icons
* Implemented delayed linking of icons so registrataion order does not matter for dependencies

### 0.9.2
Released: 7/7/2026

* Fixing multi-lib loading appraoch

### 0.9.1
Released: 6/11/2026

Fixing case where Board could be nil causing a failure

### 0.9.0
Released: 05/07/2026

Adding support for stateful icons - e.g. cheap plating - icons that change if the corresponding skill has been used or not

### 0.8.2
Released: 05/01/2026

Optimizations to redraw less and recreate less to remove some cases where I was seeing noticable lag

### 0.8.1
Released: 04/10/2026

Fixing some issues with timing when adding icons and displaying vanilla icons in deployment phase

### 0.8.0
Released: 03/28/2026

Initial release. Works for massive but has some issue with exta UIs some icons like flying are use in

## TutorialTips
Current Release: 1.5.0

### 1.5.0
Released: 7/17/2026

* Updated from Lemonymous TutorialTips v1.4 (profile-path storage, map editor guard, Assert API, lowercase methods with PascalCase aliases)
* Kept custom rootId Init support from 1.2 so WeaponPreview/shared libs can own tip namespaces across mods

### 1.2.0
Released: 6/11/2026

* Included to support WeaponPreview and updated to allow specifying a rootId instead of always using mod.id to support weaponPreview using it

## WeaponArmed
Current Release: 2.1.0

### 2.1.0
Brought in from Lemonymous' repo in support of ArtilleryArc. No changes

## WeaponPreview
Current Release: 4.2.1

### 4.2.1
Released: 12/4/2026

* Made to work with replace repair skills
* Adding safe calls in WeaponPreview to make it more resilient to other script failures

### 4.2.0
Released: 10/15/2026

* Reverted queued attack preview icons to be keyed by pawn with options to always display icons
* Fixed issue with hovering showing the icons on wrong pawns, icons being delayed before adding, and icons getting stuck
* Added new keybind for G key that shows selected pawn while viewing attack tooltips
* Made it work without tooltips or the default multihit icon

### 4.1.0
Released: 6/11/2026

* Added support for grouping of icons so we can show when a bunch of icons would be displayed
* Added tool tips via H key for showing details for preview with details (mainly for the above grouped icons case)
* Added tutortialtips lib for group icons and tool tips for weapon preview
* Fixed issues with dynamically changing target area skill effects

### 4.0.2
Released: 05/07/2026

* Fixed issues with queued icons not getting cleared out on skill execution and being added without associated pawns

### 4.0.1
Released: 03/30/2026

Fixed issue with animations not playing in preview

### 4.0.0
Released: 03/28/2026

Copied from Lemonymous and updated to handle multiple traits by appending text together and cycling through images