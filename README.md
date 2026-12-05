# MeowBar

A tiny native macOS menu bar app that plays a cat meow. It uses AppKit and
AVFoundation, with no external dependencies. The bundled CC0 WAV plays by
default; native synthesis remains available when no custom sound is present.

## Build and run

```sh
./build.sh
```

The script builds and ad-hoc signs `MeowBar.app`, then launches it. Click the
cat icon to meow; right-click or Control-click it for the menu and quit option.

To use another custom sound, add a `.wav` or `.m4a` file to `Sounds` and rebuild.
The app uses the first sound in alphabetical order.

## License

The source code is MIT-licensed; see [LICENSE](LICENSE). The bundled audio is
CC0 1.0; see [Sounds/README.md](Sounds/README.md).
