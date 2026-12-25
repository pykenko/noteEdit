<p align="center"><img src="Resources/AppIcon.png" width="160" alt="noteEdit logo"></p>

# noteEdit

A simple, native text editor for macOS. It opens on a blank page, stays plain text, and comes with themes.

## Features

- 12 built-in themes, plus your own: duplicate one, change its colors, import or export it
- Can follow macOS light and dark mode, with a theme for each
- Tabs, line numbers, find and replace, go to line, zoom, word count
- No curly quotes or autocorrect
- Keeps a file's text encoding and line endings when saving
- Opens `.rtf` files as a plain-text copy, leaving the original alone

## Build it

You need macOS 13 or later and Apple's command line tools with Swift 5.9 or later. The full Xcode app isn't required.

```sh
xcode-select --install     # skip if you already have the tools
./build.sh                 # creates build/noteEdit.app
open build/noteEdit.app
```

To build and copy it to `/Applications`, replacing any noteEdit already there:

```sh
./build.sh --install
```

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘T | New tab |
| ⌥⌘T | Next theme |
| ⌘F / ⌥⌘F | Find / find and replace |
| ⌘L | Go to line |
| ⌘+ / ⌘- / ⌘0 | Zoom in / out / reset |
| ⌘, | Settings and themes |

noteEdit autosaves changes to files you have already saved. Use **File > Revert to Saved** to go back.

## Contributing

The code is in `Sources/noteEdit`. To add a built-in theme, add a line to the list in `Theme.swift`.

To change the icon, replace `Resources/AppIcon.png` (1024×1024) and build again. `AppIcon.svg` is the editable original.

## License

[MIT](LICENSE)
