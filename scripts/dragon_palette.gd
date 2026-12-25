class_name DragonPalette
extends RefCounted
## Turns a dragon's colour genes into the small picture the shader looks colours up in.
## Across: material * 8 + shade. Down: deep shadow, shadow, lit, highlight, inner line, outline.

const MATERIALS := 16
enum { SKIN = 1, BELLY, WING, HORN, SPIKE, CLAW, INK, EYE_WHITE, IRIS, PUPIL, SHINE, BLUSH, GEM, MARK }
const UNSHADED := [INK, EYE_WHITE, IRIS, PUPIL, SHINE]


static func make(dragon: DragonGenes) -> ImageTexture:
	var skin: Array = DragonGenes.SKIN_COLORS[dragon.choice("skin_color")]
	var wing: Array = DragonGenes.WING_COLORS[dragon.choice("wing_color")]
	var horn: Array = DragonGenes.HORN_COLORS[dragon.choice("horn_color")]
	var eye: Array = DragonGenes.EYE_COLORS[dragon.choice("eye_color")]
	var body := Color(skin[0])
	var dark := Color(skin[1])
	var belly := Color(skin[2])
	var mark := Color(skin[3 + dragon.genes.mark])
	var ink := _times(dark, 0.2)
	# Each material runs from its first colour (shade 0) to its second (shade 7).
	var ramps := {
		SKIN: [dark, _times(body, 1.08)],
		BELLY: [Color(belly.r * 0.86, belly.g * 0.70, belly.b * 0.62), belly],
		WING: [Color(wing[0]), Color(wing[1])],
		HORN: [Color(horn[1]), Color(horn[0])],
		SPIKE: [_times(Color(wing[0]), 0.72), Color(wing[0]).lerp(Color(wing[1]), 0.25)],
		CLAW: [Color(horn[0]), Color(horn[0])],
		INK: [ink, ink],
		EYE_WHITE: [Color("b9c4dd"), Color("fffaf2")],
		IRIS: [Color(eye[1]), Color(eye[0])],
		PUPIL: [Color("140c1c"), Color("140c1c")],
		SHINE: [Color.WHITE, Color.WHITE],
		BLUSH: [body.lerp(Color("ff7d86"), 0.4), body.lerp(Color("ff7d86"), 0.4)],
		GEM: [Color(wing[0]), Color(wing[1])],
		MARK: [_times(mark, 0.8), mark],
	}
	var image := Image.create_empty(MATERIALS * 8, 6, false, Image.FORMAT_RGB8)
	for material: int in ramps:
		for shade in 8:
			var base: Color = ramps[material][0].lerp(ramps[material][1], shade / 7.0)
			for light in 4:
				image.set_pixel(material * 8 + shade, light, base if material in UNSHADED else lit(base, light))
			var deep := lit(base, 0)
			image.set_pixel(material * 8 + shade, 4, _times(deep, 0.72))
			image.set_pixel(material * 8 + shade, 5, Color(deep.r * 0.10 + 0.095, deep.g * 0.10 + 0.05, deep.b * 0.10 + 0.14))
	return ImageTexture.create_from_image(image)


## Shadows get deeper and cooler, highlights lighter and warmer, like hand-picked pixel art colours.
static func lit(color: Color, light: int) -> Color:
	var hue := color.h * 360.0
	var shift: float = [26.0, 12.0, 0.0, -8.0][light]
	hue += -shift * 0.55 if hue < 60.0 else shift
	var saturation: float = color.s * [1.12, 1.10, 1.02, 0.80][light] + (0.05 if light < 2 else 0.0)
	var value: float = color.v * [0.46, 0.70, 0.93, 1.10][light] + (0.06 if light == 3 else 0.0)
	return Color.from_hsv(fposmod(hue, 360.0) / 360.0, clampf(saturation, 0.0, 1.0), clampf(value, 0.0, 1.0))


static func _times(color: Color, by: float) -> Color:
	return Color(minf(1.0, color.r * by), minf(1.0, color.g * by), minf(1.0, color.b * by))
