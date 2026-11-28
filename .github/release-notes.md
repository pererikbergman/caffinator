Caffinator keeps your Mac awake, one cup of coffee at a time. Universal app for Apple Silicon and Intel, macOS 13 or later.

## Install

1. Download **Caffinator-{{VERSION}}.zip** below and double-click it to unzip.
2. Drag **Caffinator.app** into **Applications**. If you're updating, quit the old version first and replace it.
3. Open it. macOS will block it the first time, because the app isn't notarised by Apple. Allow it in **one** of these ways:
   - **System Settings → Privacy & Security**: scroll to *"Caffinator" was blocked*, click **Open Anyway**, and confirm.
   - **Terminal**:
     ```sh
     xattr -dr com.apple.quarantine /Applications/Caffinator.app
     open /Applications/Caffinator.app
     ```

The coffee brewer then shows up in your menu bar. Full instructions are in the [README](https://github.com/pererikbergman/caffinator#install).

## Verify the download

```sh
shasum -a 256 -c Caffinator-{{VERSION}}.zip.sha256
```

SHA-256: `{{SHA256}}`
