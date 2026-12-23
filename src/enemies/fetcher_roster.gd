class_name FetcherRoster
extends Resource
## Which animals the story has: each has a number, counting from 1, a name
## and the ground it belongs to. The number goes with the animal to every
## peer (Monster.roster_number) and into what the story remembers of it
## (`fetcher.<number>`). The names are for the book and the story's own
## words: never for the kill feed or a label, which say ASHMAW.

## Its name, by number less one.
@export var names: PackedStringArray = PackedStringArray()
## The den it goes home to, by number less one: an index into the yard's
## dens (MonsterPacks.get_dens), or -1 for one whose ground is elsewhere.
@export var dens: PackedInt32Array = PackedInt32Array()


## How many there are: numbers run from 1 to this.
func count() -> int:
	return names.size()


func has_number(number: int) -> bool:
	return number >= 1 and number <= count()


## The name of animal `number`; empty for nobody.
func name_of(number: int) -> String:
	return names[number - 1] if has_number(number) else ""


## The den animal `number` goes home to; -1 for none in the yard.
func den_of(number: int) -> int:
	return dens[number - 1] if number >= 1 and number <= dens.size() else -1


## The numbers of the animals of den `den_index`, lowest first.
func of_den(den_index: int) -> PackedInt32Array:
	var numbers: PackedInt32Array = PackedInt32Array()
	for index: int in dens.size():
		if dens[index] == den_index:
			numbers.append(index + 1)
	return numbers
