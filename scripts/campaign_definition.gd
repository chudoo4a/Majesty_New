extends Resource
class_name CampaignDefinition

@export var title: String
@export var origin: String
@export var destination: String
@export_multiline var intro: String
@export_multiline var peaceful: String
@export_multiline var hostile: String
@export var meadow_event: String
@export var ridge_event: String
@export var gift_event: String

enum Goal { ESCORT, CROSSING, RING, HOLD }
@export var goals: Array[Goal] = []
@export_range(1, 120) var hold_seconds := 15
