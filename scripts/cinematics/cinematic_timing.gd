class_name CinematicTiming
extends Resource
## Editable timing for the "Kristal di Timur" opening insert.
##
## Behavior stays in EastCrystalScript; this resource only owns durations,
## shot marks and subtitle marks, so they can be tuned in the Inspector without
## touching code. Saved at resources/cinematics/east_crystal_timing.tres.

@export var insert_duration := 12.0
@export var return_duration := 1.5
## Used when quests.json has no pan_ticks for the cutscene.
@export var pan_fallback_ticks := 160.0
@export var shot_marks: Array[float] = [0.0, 3.0, 7.0]
@export var shot_titles: Array[String] = ["Kampung Vektor", "Vektor menoleh", "Kristal di timur"]
## [time, subtitle] pairs relative to the insert start, same text as the
## legacy browser overlay.
@export var subtitle_marks: Array = [
	[0.0, "Kampung Vektor, pagi itu. Cahaya kristal di timur mulai redup."],
	[3.0, "Vektor berhenti. Angin membawa bisikan dari timur."],
	[7.0, "Kristal penjaga berkedip di kejauhan..."],
	[10.2, "...lalu cahayanya meredup."],
]
