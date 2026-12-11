class_name LegacyContentDocument
extends Resource
## Editor-authored copy of one legacy content document.
##
## Generated from `data/legacy/v1/<name>.json` by
## `tools/bake_legacy_content.gd`; afterwards the .tres under `resources/legacy/`
## is the authoring surface (payload is editable in the Inspector). The legacy
## JSON stays in the repo as the frozen contract and as the fallback when a
## document is missing.

## Legacy document name, e.g. "party" or "dialogues".
@export var document := ""
@export var contract_version := ""
@export var schema := ""
## The whole parsed document, same shape the runtime used to read from JSON.
@export var payload: Dictionary = {}
