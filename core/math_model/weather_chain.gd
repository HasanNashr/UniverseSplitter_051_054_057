extends RefCounted
## Bab 5 - Markov chain for the Vector Valley weather.
##
## Three states (Cerah / Gerimis / Badai) form a column-stochastic chain:
##   P = [[0.7, 0.3, 0.2],   # -> Cerah
##        [0.2, 0.5, 0.4],   # -> Gerimis
##        [0.1, 0.2, 0.4]]   # -> Badai
## so every column sums to one exactly like the battle stance matrix.

const MarkovChain = preload("res://core/math_model/markov_chain.gd")
const STATES: Array[String] = ["Cerah", "Gerimis", "Badai"]
const MATRIX: Array = [
	[0.7, 0.3, 0.2],
	[0.2, 0.5, 0.4],
	[0.1, 0.2, 0.4],
]
## Ambient tints used by the HUD overlay (alpha stays low so the world stays
## readable; the value is presentation only, never gameplay balance).
const TINTS: Array[Color] = [
	Color(0.0, 0.0, 0.0, 0.0),
	Color(0.10, 0.20, 0.28, 0.16),
	Color(0.04, 0.07, 0.14, 0.30),
]


static func label(index: int) -> String:
	return STATES[clamp_index(index)]


static func clamp_index(index: int) -> int:
	return clampi(index, 0, STATES.size() - 1)


## Column `from` of the matrix: the probability of each next state.
static func next_odds(from_index: int) -> Array:
	var column: Array = []
	var source := clamp_index(from_index)
	for row in MATRIX:
		column.append(float((row as Array)[source]))
	return column


## One sampled step. `roll` in [0, 1) keeps the call deterministic for tests.
static func next_index(from_index: int, roll: float) -> int:
	return MarkovChain.sample(next_odds(from_index), roll)


static func tint(index: int) -> Color:
	return TINTS[clamp_index(index)]


## Long-run weather mix, used by the journal/analysis panel and tests.
static func stationary() -> Array:
	return MarkovChain.stationary(MATRIX)
