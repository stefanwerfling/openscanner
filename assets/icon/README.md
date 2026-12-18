# App icon and splash screen

The SVG files are the source; the PNGs are rendered from them:

```sh
cd assets/icon
rsvg-convert -w 1024 -h 1024 foreground.svg -o foreground.png
rsvg-convert -w 1024 -h 1024 background.svg -o background.png
magick background.png foreground.png -composite icon.png
magick icon.png -resize 192x192 -strip app_logo.png  # in-app logo
magick foreground.png -alpha extract -background white -alpha shape monochrome.png
rsvg-convert -w 1152 -h 1152 foreground.svg -o splash_android12.png
rsvg-convert -w 768 -h 768 foreground.svg -o splash.png
cd ../..
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

The foreground keeps its content inside the adaptive icon safe zone
(a circle with radius 313 px around the center of the 1024 px canvas).
