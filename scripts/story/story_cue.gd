class_name StoryCue
extends Resource
## What can be picked up from across the street (docs/design.md#story-template):
## one behavior and one sound. Stop and listen brings the sound closer.

## The animation that gives them away, e.g. &"talking_alone".
@export var behavior: StringName
## Empty until the audio pass.
@export var sound: AudioStream
## The sound in words, for players who can't hear it, e.g. "A radio, through a door".
@export var caption: String
