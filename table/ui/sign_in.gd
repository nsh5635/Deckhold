class_name SignIn
extends RefCounted
## The door to an account at Google or Apple. Until data/cloud.json is there, nobody can sign in and the buttons say so.

signal changed ## state() has become another

static var it := SignIn.new() ## the one door of the game


## which: "google" or "apple". When somebody is signed in, this opens the window of the account
static func ask(_which: String) -> void:
	pass


## "off": not to be had yet, "out": nobody is signed in, "busy": on the way, "in": signed in
static func state(_which: String = "google") -> String:
	return "off"
