# Ways to contribute

[Deutsch](ROADMAP.md) · **English**

These tasks are open. They're ordered by how useful they are when you first work with the app.

## 1. Explain missing project effects · Getting started

In [ContentView.swift](../Source/ContentView.swift), `imageFor` and `layerSource` do not produce a usable image for unknown IDs. Add a message in the layer list and a way to pick an available effect. Test with a project copy containing an unknown ID. Simply opening and saving the project must preserve the original ID.

## 2. Make the effect library searchable · Interface

Start with the effect picker in `MappingEditorView`. Bring names, IDs, and required maps together in the Swift model. Searching for “Vortex” (“Strudel” in German) should find all 20 variants for that mode. Clearing the search must preserve the current selection.

## 3. Add an original Metal pattern · Graphics

Extend `studioField` in [Effects.metal](../Source/Effects.metal) and the pattern list in [ContentView.swift](../Source/ContentView.swift). Check the bounds 20 and 116, the menu entries, layer names, and [MetalSmoke.swift](../Tests/MetalSmoke.swift). An additional pattern needs four free IDs. Check for conflicts with existing private IDs before assigning them. Old projects must keep showing the same effects.

## 4. Find Python on more Macs · Device integration

[LF1Workflow.swift](../Source/LF1Workflow.swift) already looks for a scan environment and Homebrew paths. Diagnostics and live control use a fixed path in `ContentView.swift`. Consolidate interpreter selection. Test on Apple Silicon, on an Intel Mac, and with a missing module. The error should name the interpreter in use and the missing package.

## 5. Narrow down publishing errors · Tests

Add an automated offline test for [publisher.py](../Resources/LF1Tools/publisher.py) with two differently colored clips. Check order, repeats, timing, and filenames in the manifest for `loop` and `once`. If a clip is missing, no apparently valid output archive should remain.

## 6. Stabilize render timing · Video

[ShowMovie.swift](../Source/ShowMovie.swift) records in real time. Inspect timestamps under high GPU load. One option for precomputed effects is to use a fixed render time per frame. Check the duration and frame sequence of a ten-second clip. Keep the separate requirements of live audio and linked video in mind.
