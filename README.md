# To Do

A "To Do" app catering to my own preferred way of tracking tasks and routines. 

```bash
# run emulator
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only ~/Android/Sdk/emulator/emulator -avd DEV_Oppo_API_31

#Swap DEV_Oppo_API_31 for another AVD name if needed — ~/Android/Sdk/emulator/emulator -list-avds shows the options (you also have Pixel_8_Pro_API_35).

fvm flutter run --flavor dev
fvm flutter run --flavor prod --release

# to regenerate icons
fvm dart run flutter_launcher_icons
```

## App usage (proof of concept)

The **App Usage** menu entry shows today's time in TikTok, Duolingo and AnkiDroid, and a popup appears over TikTok at regular intervals of use: every minute in dev (for testing), every 20 minutes in prod. Android only. Both need enabling from that screen:

- **Usage access**, to measure the time
- **Accessibility**, to show the popup

For an APK installed from a file, Android may say "Restricted setting": open the app's App info, tap ⋮, then "Allow restricted settings". Enable the popup in only one of the dev and prod apps, or you'll get two.

## Things left  to do...

...until finished:

- ?? swap categories for ike style urgent x important ??
- migrate to material 3
- fix all build warnings and vscode problems
- ui fixes
- - add buttons are awful, redo 
- - pretty print json in export?
- - change flag for arrow up? or remove flags???
- refactor structure
- publish to play store
- fix ndk version error, see https://github.com/flutter/flutter/issues/168906

...someday maybe:

- animated loading bar for daily progress
- group tasks by category in task list
