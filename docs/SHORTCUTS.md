# Heed for macOS Shortcuts, Services & Automations

Heed runs 100% locally on your Mac and plugs cleanly into macOS right-click menus, Apple Shortcuts, and scripts without sending anything to the cloud.

## 1. Built-in right-click Services (zero setup)
Once Heed is in `/Applications`:
- **Highlight any text or link** in Mail, Messages, Safari, or Notes -> right-click -> **Services -> Check with Heed**
- **Right-click any image** -> **Services -> Check image with Heed**
- **Right-click any file in Finder** (`.pdf`, `.zip`, `.dmg`, `.pkg`, `.eml`, `.docm`, `.command`, `.mobileconfig`, etc.) -> **Services -> Check with Heed**
- Or press **`Control-Option-H`** anywhere to check whatever you just copied (text, link, screenshot, or Finder-copied file).

## 2. Apple Shortcuts & `heed://` URL scheme
Heed registers the local `heed://` URL scheme so Shortcuts, Raycast, Alfred, or StillSentry can pass an item straight into Heed:

- Check text or a link:
  ```
  heed://check?text=URL_ENCODED_TEXT
  ```
- Check a local file:
  ```
  heed://check?file=/Users/you/Downloads/example.pdf
  ```

### Make a "Check with Heed" Share Sheet Shortcut in 15 seconds
1. Open the **Shortcuts** app on your Mac and click **+**.
2. In the right sidebar (Details), check **Use as Quick Action -> Finder** and **Services Menu** (Receive: Text, URLs, Images, Files).
3. Add **URL Encode** (on Shortcut Input) -> **URL** (`heed://check?text=[URL Encoded Text]`) -> **Open URLs**.
4. Name it **Look closer with Heed**. Now it appears in the macOS Share menu across Safari, Mail, and Messages.

## 3. Command-line check (for scripts or Shortcuts "Run Shell Script")
```sh
/Applications/Heed.app/Contents/MacOS/Heed --check "URGENT: Your account has been suspended..."
/Applications/Heed.app/Contents/MacOS/Heed --inspect ~/Downloads/some-installer.dmg
```

## 4. Browser Extension (Chrome, Brave, Edge, Arc)
Build the zero-network Manifest V3 extension from this repo:
```sh
sh tools/build-extension.sh
```
Then open `chrome://extensions`, enable **Developer mode**, and **Load unpacked** -> `dist/extension`.
