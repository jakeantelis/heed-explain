# Heed Browser Extension (Chrome, Brave, Edge, Arc)

Right-click any link or highlighted text on a web page and choose **Look closer with Heed**. Runs the exact same `src/` engine 100% locally inside your browser — zero network requests, zero `host_permissions`, zero saved history.

## Build and load locally

```sh
sh tools/build-extension.sh
```

Then in Chrome / Brave / Edge / Arc:
1. Open `chrome://extensions`
2. Switch on **Developer mode**
3. Click **Load unpacked** and choose `dist/extension`
