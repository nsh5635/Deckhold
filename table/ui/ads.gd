class_name Ads
extends RefCounted
## The one door to advertisements. The game only asks whether there is one, and shows it; who brings it, stands in `service`:
## anything with is_ready() -> bool and play(done: Callable), which calls done(true) when it was seen to its end.
## Until there is a real one, the test page AdPage takes its place (data/ads.json).

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ads.json"))
static var service: Object


## The test page takes the place while no real service is there; a new one when the screens are made anew in another language
static func stand_in(page: AdPage) -> void:
	if data["test"] and (not is_instance_valid(service) or service is AdPage):
		service = page


static func ready() -> bool:
	return is_instance_valid(service) and service.is_ready()


static func play(done: Callable) -> void:
	if ready():
		service.play(done)
	else:
		done.call(false)


## What an advertisement adds to so much gold
static func more(gold: int) -> int:
	return gold * (int(data["times"]) - 1)
