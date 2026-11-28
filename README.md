# Track Sound

![Track Sound interface screenshot](images/README-interface.png)

A standalone CSP Lua app for making distant cars more audible from trackside TV/replay cameras. 

Enable **Track Sound** in CSP's Lua apps and open its app window. Both settings
are saved automatically:

- **Switch:** flick down to bypass Track Sound entirely (normal volume restored
  at once and left alone), for A/B testing against the original audio.
- **Knob:** drag, scroll or double-click (for 11). **0** leaves the original
  audio; **11** (default) compensates for the measured distance fall-off
  towards the loudness of one car behind a chase camera.
- **Meter:** shows the boost being applied live, from 0 to +18 dB.

The boost accounts for every connected car, not just the selected driver, so a
nearby pack reduces the gain. It uses a 7 m reference distance,
0.6 fall-off exponent, smoothing and maximum multiplier of 8 (about +18 dB).
Other camera modes retain their normal volume. Unloading or reloading the app
restores the normal multiplier.

The window can be resized from its corner; the controls scale to fit, and their 
512 px images stay sharp up to the maximum (four times the default size). It fades 
completely when not hovered or focused; once fully faded it draws nothing at all, 
and the meter needle rests until the window is seen again.
Audio continues with the window hidden or closed.

## Limitations

CSP's master volume multiplier affects all sounds, not just engines; this does
not replace car sound banks or change their audible range. If a car's sound is
already completely culled at a distance, boosting cannot recover it. Loud sound
banks can still clip: turn the knob down if necessary.

Use only one app controlling camera audio gain.

## Validation

From this folder, run `lua tests.lua`. Tests use mocked CSP APIs to check the
gain model, camera transitions, pack handling, saved settings, knob, switch,
meter needle, scaling, fading and cleanup. Actual loudness and the look of the
controls also need an in-game check.

## Credits

The leather background (`images/leather.jpg`) is
[Webtreats Black Leather Pattern](https://www.flickr.com/photos/webtreatsetc/4563281265)
by [webtreats](https://www.flickr.com/photos/webtreatsetc/), licensed under
[CC BY 2.0](https://creativecommons.org/licenses/by/2.0/). It has been resized
from 1024 px to a 512 px seamless tile and recompressed.

## Licence

Track Sound is licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); the leather texture
remains under CC BY 2.0. See [LICENCE](LICENCE).
