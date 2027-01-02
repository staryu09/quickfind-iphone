# Step On

Saves your weight on the iPhone each time you step on a Renpho ES-26M, and keeps a food diary. Needs iOS 17 or later. Estimating calories from food photos needs iOS 27 and Apple Intelligence. Weights and photos stay on the phone.

## Install from Windows

1. On GitHub, make a repository and upload everything in this folder. If `.github` does not upload, use *Add file > Create new file*, name it `.github/workflows/build.yml` and paste in the contents.
2. Open **Actions**, wait for the green tick, then download **StepOn-iPhone-app** and unzip it to get `StepOn.ipa`.
3. In Sideloadly, plug in the iPhone, drag in `StepOn.ipa`, turn on automatic refresh and press *Start*.
4. Close the Renpho app, open Step On, press **Find my scale** and step on.

If the build has a red cross, download **build-details** and send `build.log` to Claude.

## Keep it working

- Leave Step On in the app switcher. Swiping it closed stops iOS waking it.
- On a free Apple Account it must be refreshed every 7 days. The app warns you a day ahead. Never delete it to refresh it, because that deletes the weights and the diary.
