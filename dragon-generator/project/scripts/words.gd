class_name Words
extends RefCounted
## English and German words of the generator. German devices get German.

const UI := {
	"undo": ["Undo", "Zurück"], "new": ["New dragon!", "Neuer Drache!"], "group": ["Group", "Gruppe"],
	"close": ["Back", "Zurück"], "more": ["New group!", "Neue Gruppe!"], "pick": ["Pick one!", "Such dir einen aus!"],
}
const GENES := {
	"body": ["Body", "Körper"], "horns": ["Horns", "Hörner"], "wings": ["Wings", "Flügel"], "tail": ["Tail", "Schwanz"],
	"crest": ["Back", "Rücken"], "ears": ["Ears", "Ohren"], "pattern": ["Pattern", "Muster"], "mark": ["Markings", "Zeichen"],
	"skin_color": ["Skin", "Haut"], "wing_color": ["Wing colour", "Flügelfarbe"], "horn_color": ["Horn colour", "Hornfarbe"], "eye_color": ["Eyes", "Augen"],
}
## Choices by gene; the colour genes share one list because they show a colour sample as well.
const CHOICES := {
	"body": {"ranger": ["Ranger", "Ranger"], "titan": ["Titan", "Titan"], "noble": ["Noble", "Edel"], "drake": ["Drake", "Echse"]},
	"horns": {"sabre": ["Sabre", "Säbel"], "ram": ["Ram", "Widder"], "stag": ["Stag", "Hirsch"], "crown": ["Crown", "Krone"], "unicorn": ["Unicorn", "Einhorn"], "bull": ["Bull", "Stier"], "spiral": ["Spiral", "Spirale"], "bolt": ["Bolt", "Zacken"]},
	"wings": {"bat": ["Bat", "Fledermaus"], "royal": ["Royal", "König"], "feather": ["Feather", "Federn"], "blade": ["Blade", "Klinge"], "petal": ["Petal", "Blüte"], "crystal": ["Crystal", "Kristall"]},
	"tail": {"leaf": ["Leaf", "Blatt"], "spade": ["Arrow", "Pfeil"], "flame": ["Flame", "Flamme"], "mace": ["Mace", "Keule"], "fan": ["Fan", "Fächer"], "crystal": ["Crystal", "Kristall"]},
	"crest": {"spikes": ["Spikes", "Stacheln"], "plates": ["Plates", "Platten"], "sail": ["Sail", "Segel"], "mane": ["Mane", "Mähne"], "crystals": ["Crystals", "Kristalle"], "none": ["Smooth", "Glatt"]},
	"ears": {"fin": ["Fins", "Flossen"], "long": ["Long", "Lang"], "frill": ["Frill", "Kragen"], "tuft": ["Tufts", "Büschel"]},
	"pattern": {"plain": ["Plain", "Keins"], "stripes": ["Stripes", "Streifen"], "spots": ["Spots", "Flecken"], "runes": ["Runes", "Runen"], "saddle": ["Saddle", "Sattel"], "patches": ["Patches", "Felder"], "socks": ["Socks", "Socken"], "stars": ["Stars", "Sterne"], "bands": ["Bands", "Ringe"], "lightning": ["Lightning", "Blitz"], "freckles": ["Freckles", "Tupfen"], "flames": ["Flames", "Flammen"], "scales": ["Scales", "Schuppen"]},
	"mark": {"light": ["Light", "Hell"], "dark": ["Dark", "Dunkel"], "bright": ["Bright", "Bunt"], "glow": ["Glowing", "Leuchtend"]},
	"color": {
		"jade": ["Jade", "Jade"], "gold": ["Gold", "Gold"], "coal": ["Coal", "Kohle"], "ruby": ["Ruby", "Rubin"], "ice": ["Ice", "Eis"], "leaf": ["Leaf", "Blatt"], "plum": ["Plum", "Pflaume"], "snow": ["Snow", "Schnee"],
		"sand": ["Sand", "Sand"], "ocean": ["Ocean", "Meer"], "coral": ["Coral", "Koralle"], "rose": ["Rose", "Rose"], "copper": ["Copper", "Kupfer"], "forest": ["Forest", "Wald"], "mint": ["Mint", "Minze"], "night": ["Night", "Nacht"],
		"ember": ["Ember", "Glut"], "sky": ["Sky", "Himmel"], "violet": ["Violet", "Veilchen"], "cream": ["Cream", "Creme"], "crimson": ["Crimson", "Purpur"], "moss": ["Moss", "Moos"], "aqua": ["Aqua", "Wasser"], "pink": ["Pink", "Pink"],
		"dusk": ["Dusk", "Abend"], "silver": ["Silver", "Silber"], "sunset": ["Sunset", "Orange"], "honey": ["Honey", "Honig"], "ivory": ["Ivory", "Elfenbein"], "frost": ["Frost", "Frost"], "shadow": ["Shadow", "Schatten"], "golden": ["Golden", "Golden"],
		"blood": ["Red", "Rot"], "emerald": ["Emerald", "Smaragd"], "sapphire": ["Sapphire", "Saphir"], "amber": ["Amber", "Bernstein"], "blue": ["Blue", "Blau"], "green": ["Green", "Grün"], "red": ["Red", "Rot"], "yellow": ["Yellow", "Gelb"],
	},
}
static var language := 1 if OS.get_locale_language() == "de" else 0


static func ui(key: String) -> String:
	return UI[key][language]


static func gene(key: String) -> String:
	return GENES[key][language]


static func choice(gene_key: String, value: String) -> String:
	return CHOICES["color" if gene_key.ends_with("_color") else gene_key][value][language]
