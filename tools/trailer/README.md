# Private trailer

The preview uses scripted camera paths inside the actual station and a condensed sound edit. It shows late events, including the figure behind the south door, but not who it is. It is not a continuous playthrough. Render from the repository root using a dedicated display. A proof plays the same minute and draws only the listed instants, so clocks, hands and lightning stand as they do in the film. `--at=11.54,52.12` after `--proof` draws other instants, in seconds. Without `--proof`, `--from=31.8` and `--to=31.8` draw the film in two parts that meet at a cut. Each part plays from the first second and numbers its frames as in the whole film. On a machine without a graphics card, `--yard=.6` draws the blurred yard behind the glass smaller and the whole picture at twice its size without multisampling, and `GALLIVM_PERF=brilinear,rho_approx` in the environment makes the texture filter of Mesa's software renderer quicker. Together they take less than half the time, and the picture looks the same.

```sh
godot --headless --path game --import
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 1280x720 -s ../tools/trailer/shots.gd -- --proof
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 1920x1080 -s ../tools/trailer/shots.gd
python3 tools/audio/trailer.py build/trailer --sync-dial
tools/trailer/encode.sh build/trailer/raw build/trailer build/HighWaterHotline.mp4
```

`--sync-dial` puts the key sounds on the frames in which the keys go down. The sound edit needs numpy, scipy and soundfile. Budget several GB for PNG capture. The exported MP4 contains an English subtitle track. The render needs the current voice assets and the audio authoring environment documented in AUDIO_DIRECTION.md. Do not upload or publish without approval.
