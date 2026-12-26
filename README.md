# Quickfind for iPhone

Search-and-open app launcher, matching the Android version. Needs iOS 17 or later.

## Turn this into an app you can install (Windows, no Mac needed)

1. **Unzip** this folder on your PC.
2. **GitHub**: sign in at github.com (free), make a new repository called `quickfind-iphone`, and choose *uploading an existing file*. Drag in everything inside this folder, including `.github`, then press *Commit changes*.
3. Open the **Actions** tab. A build starts by itself and takes a few minutes. When it has a green tick, open it and download **Quickfind-iPhone-app**. Unzip that to get `Quickfind.ipa`.
4. **Sideloadly** (sideloadly.io): install it on the PC, plug in the iPhone, drag in `Quickfind.ipa`, enter your Apple Account and press *Start*.
5. **On the iPhone**: turn on Settings > Privacy & Security > Developer Mode (it restarts), then go to Settings > General > VPN & Device Management and trust your account.

If a build has a red cross instead, download **build-details** and send `build.log` to Claude.

With a free Apple Account the app stops opening after 7 days. Run Sideloadly again with the same account, without deleting the app, and your list is kept.

## Adding apps for good

Built-in apps are listed in `Quickfind/Catalogue.swift`, one per line.
