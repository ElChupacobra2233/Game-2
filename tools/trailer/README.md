# Private trailer

The preview uses scripted camera paths inside the actual station and a condensed sound edit. It shows late-game spoilers. It is not a continuous playthrough. Render from the repository root using a dedicated display. A proof strip exercises each shot at several instants, so it does not reproduce all clock or lighting changes.

```sh
godot --headless --path game --import
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 800x450 -s ../tools/trailer/shots.gd -- --proof
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 1920x1080 -s ../tools/trailer/shots.gd
python3 tools/audio/trailer.py build/trailer
tools/trailer/encode.sh build/trailer/raw build/trailer build/HighWaterHotline.mp4
```

Budget several GB for PNG capture. The exported MP4 contains an English subtitle track. The render needs the current voice assets and the audio authoring environment documented in AUDIO_DIRECTION.md. Do not upload or publish without approval.
