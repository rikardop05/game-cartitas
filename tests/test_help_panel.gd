extends RefCounted

# The Help overlay layout (HelpPanel.layout is pure): plaque and board stay on screen, clear of the red X,
# the text sits inside the board's stone, and a text too long for the screen scrolls instead of growing past it.

const VIEWS := [Vector2(640, 360), Vector2(360, 640), Vector2(360, 800), Vector2(740, 360), Vector2(320, 480)]

# A fake wrapped-text height: chars per line from the width, `line_h` px per line.
func _height(chars: int) -> Callable:
	return func(font_size: int, width: float) -> float:
		var per_line := maxf(1.0, width / (float(font_size) * 0.5))
		return ceilf(float(chars) / per_line) * float(font_size + 3)

func test_short_text_fits_without_scrolling() -> void:
	for view in VIEWS:
		var spec := HelpPanel.layout(view, _height(330))
		var screen := Rect2(Vector2.ZERO, view)
		Assert.is_true(screen.encloses(spec["board"]), "board %s fits %s" % [spec["board"], view])
		Assert.is_true(screen.encloses(spec["plaque"]), "plaque fits %s" % view)
		Assert.is_true((spec["board"] as Rect2).encloses(spec["text"]), "text inside the board at %s" % view)
		Assert.is_true(not (spec["close"] as Rect2).intersects(spec["plaque"]), "the X never covers the plaque at %s" % view)
		Assert.is_true(not (spec["close"] as Rect2).intersects(spec["board"]), "the X never covers the board at %s" % view)
		Assert.is_true(not bool(spec["scrolls"]), "330 chars need no scroll at %s" % view)

func test_long_text_scrolls_inside_a_board_that_still_fits() -> void:
	for view in VIEWS:
		var spec := HelpPanel.layout(view, _height(4000))
		var screen := Rect2(Vector2.ZERO, view)
		Assert.is_true(screen.encloses(spec["board"]), "tall board still fits %s" % view)
		Assert.is_true(bool(spec["scrolls"]), "4000 chars scroll at %s" % view)
		Assert.is_true((spec["board"] as Rect2).encloses(spec["text"]), "scrolling text stays inside the board at %s" % view)
		Assert.equals(int(spec["font_size"]), 11, "the smallest type is used before scrolling at %s" % view)

func test_board_grows_with_the_text() -> void:
	var small := HelpPanel.layout(Vector2(360, 800), _height(100))
	var large := HelpPanel.layout(Vector2(360, 800), _height(500))
	Assert.is_true((large["board"] as Rect2).size.y > (small["board"] as Rect2).size.y, "a longer text makes a taller board")
