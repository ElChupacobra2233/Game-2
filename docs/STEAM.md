# Steam release preparation

**Private draft.** The opening chapter has a separate demo path. A public demo, Steam page, third-party account and agreements all require owner approval.

## Short description

Two phones ring in a flooded mountain town. One connects you to the present. The other brings you emergency calls from nine minutes in the future. Find each caller, change their fate, then listen to the recording again.

## About this game

It’s 11:47 PM in Bellwether, Washington. Your predecessor left the coffee warm. The last evacuation bus has nine children aboard and nowhere dry to sleep.

At 12:03, the red phone rings. A driver screams that the bridge is gone. You hear a crossing bell, a siren and a window breaking.

The call is stamped 12:12.

- Work the desk. Trace a call on a county map, find the right number and reach someone who still has time.
- Compare two versions of the same emergency. A different ending can put another caller in danger.
- Leave the desk. Check the power, search the county files and find out why the camera still shows someone in your chair.

The story contains natural disasters, implied death, children in danger, distressing calls and flashing lights. A reduced-flash setting and captioned audio clues are available.

## Engineering checklist

- The local case file in `game/profile.gd` stores discovery IDs independently of any single shift. A Steam extension may subscribe to `achievement_unlocked` and reconcile `earned` when user stats become available. Publish identifiers only after defining achievements on a private Steamworks app. A platform error must leave local saves intact.
- Use per-account storage before enabling Steam Cloud. Test cold launch, conflicting saves, backup recovery, offline mode, restart and a disconnected controller. Keep machine-specific settings, caches and test save directories out of Cloud.
- Test 1280×800 and 1280×720 with hardware input. Confirm type size, Steam overlay focus, software keyboard on the notes page, battery usage and suspend/resume. No Deck or native Windows certification has occurred.
- Submit accurate content survey disclosures for pre-generated assets, including the fictional exchange and Pine Rest photographs and synthetic dialogue. Review the current Valve terms, contributor rights, font notices and voice provenance before any release. There is no live generation service in play.

See [achievements](https://partner.steamgames.com/doc/features/achievements), [Steam Cloud](https://partner.steamgames.com/doc/features/cloud), [Deck compatibility](https://partner.steamgames.com/doc/steamdeck/compat) and [content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) guidance. For pricing and review evidence see [MARKET.md](MARKET.md).
