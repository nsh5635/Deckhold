class_name BookView
extends PlainPage
## How the game goes: three steps, and what decides a match. The cards themselves are in AlbumView.


func _init() -> void:
	super("이기는 법")
	head("play", "이렇게 이깁니다")
	column.add_child(StepsView.new())
	var facts := HelpView.new()
	facts.custom_minimum_size.y = 24
	facts.tell("", [["clock", "2분 승부", HelpView.BLUE], ["flag", "땅이 많으면 승리", HelpView.GOLD], ["land", "땅마다 마나 +15%", HelpView.GREEN]])
	column.add_child(facts)
	head("land", "땅 차지하기", Style.MINT)
	for line: String in ["유닛을 3초 두면 고리가 차고 우리 땅이 됩니다.", "적이 함께 있으면 멈춥니다. 먼저 몰아내세요.",
			"땅의 작은 그림을 누르면 효과를 볼 수 있습니다."]:
		var l := Style.label(line, 15, Color("d6cdb6"), Style.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(l)
