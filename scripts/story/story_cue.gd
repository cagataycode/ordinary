class_name StoryCue
extends Resource
## What can be picked up from across the street (docs/design.md#story-template):
## one behavior, what the resident is overheard saying, and the sound of an
## object nearby. Stop and listen brings both closer.
##
## People get speech bubbles and objects get sound captions
## (docs/design.md#dialogue): the line shows in a bubble over the resident,
## the caption over the object the sound comes from (SituationSpot.cue_source).
## Neither names the person or what's wrong.

## The animation that gives them away, e.g. &"talking_alone".
@export var behavior: StringName
## What the hero overhears the resident saying, in one bubble (three lines of
## about 28 characters), or "" if they say nothing. "…" when there are no
## clear words.
@export var line: String
## The object's sound. Empty until the audio pass.
@export var sound: AudioStream
## The object's sound in words, for players who can't hear it, e.g.
## "A radio, through a door". Never a person's voice: that's the line.
@export var caption: String
