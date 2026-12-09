# godot-ios-engine

Builds a smaller Godot engine for iPhone and iPad (the release export
template's `libgodot.a`) from Godot's own open-source code, with some engine
parts switched off to make the app download smaller.

What is in this repository:

- `profiles/<name>/profile.py`, `profile_ios.py`: which Godot build options
  are on or off (Godot's own SCons options).
- `profiles/<name>/patches/`: small fixes to Godot's source.
- `tools/build.sh` and `.github/workflows/build.yml`: the build.

What is not here: no game, no game code, scenes, art, sounds, levels or
texts, no keys, no store or account details. A build only compiles Godot
(https://github.com/godotengine/godot, MIT licence) and publishes the result
as a release. It runs only when started by hand.

Godot Engine is Copyright (c) 2014-present Godot Engine contributors and
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur, under the MIT licence
(see LICENSE.godot.txt in each release and https://godotengine.org/license).
