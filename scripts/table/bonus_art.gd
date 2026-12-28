extends RefCounted
## Separate print sheet for the twelve singletons. Cell 34 stays transparent
## so the normal blank-face shader value hides these tiles in the wall too.

const NUMBERS := ["M11 18L21 9V34", "M10 15Q20 1 27 14Q30 20 10 33H29", "M10 10H28L16 20Q37 17 25 32Q17 37 10 31", "M25 34V9L8 26H32"]
const SEASONS := [
	"M22 51H74M27 63H70M12 76H84M50 39Q46 76 11 92M57 76L84 92M29 88H67V119H29ZM30 103H66",
	"M13 41H83M48 41L42 51M25 51H72V83H25ZM26 62H71M26 73H71M39 83L15 101M33 93H70Q56 114 14 120M33 95Q51 115 83 120",
	"M41 42L15 49M28 46V120M11 66H44M28 67L10 99M30 72L41 84M51 60L55 78M84 56L72 76M65 42Q65 106 43 118M65 78Q72 107 86 117",
	"M40 40L17 66M34 49H72Q62 83 11 92M30 57Q49 80 85 88M40 90L55 98M33 107L61 120"
]
const ANIMALS := [
	'<path fill="#153d42" d="M12 22L36 37Q49 33 60 37L84 22L81 81Q77 111 48 113Q16 110 14 81Z"/><path stroke="#efc069" stroke-width="6" d="M26 65L40 69M57 69L71 65M42 84H54L48 90Z"/><path stroke="#982c1b" stroke-width="4" d="M6 80L32 85M6 94L32 91M90 80L64 85M90 94L64 91"/>',
	'<path fill="none" stroke="#ac3823" stroke-width="6" d="M64 62Q90 23 59 16Q38 12 34 29"/><path fill="#263958" d="M7 98Q14 35 64 48Q93 57 83 91Q79 114 7 98"/><circle cx="36" cy="55" r="18" fill="#263958"/><circle cx="36" cy="55" r="10" fill="#bd5340"/><circle cx="26" cy="82" r="5" fill="#fff5cf"/><circle cx="9" cy="98" r="5" fill="#b82c21"/>',
	'<path stroke="#a5341d" stroke-width="6" d="M38 91L34 112H21M55 91L57 112H46"/><path fill="#006354" d="M49 78Q53 24 79 38L91 65L77 55L85 81L63 64L58 87"/><path fill="#b1281a" d="M16 37Q7 12 26 23Q36 5 39 26Q57 15 45 40Z"/><path fill="#ad651c" d="M4 49L28 36L42 44Q40 75 77 68Q50 120 19 81L18 57Z"/><circle cx="27" cy="45" r="4" fill="#142333"/><path fill="#81211a" d="M35 69L60 79Q28 97 35 69"/>',
	'<path stroke="#1d3547" stroke-width="5" fill="none" d="M37 30L20 12M48 30L58 10M30 43L12 36M54 42L74 32M38 56L13 57M57 51L82 44M44 69L20 76M66 62L86 58M46 82L21 93M68 75L86 79M47 94L31 111M64 91L83 102M55 100L61 117"/><path stroke="#9e261b" stroke-width="17" fill="none" d="M41 34C41 58 70 65 52 101"/><circle cx="41" cy="31" r="13" fill="#1d3547"/>'
]


static func _plant(i: int) -> String:
	var s := '<path fill="#006347" d="M48 118Q17 109 8 70Q33 74 48 118M50 118Q58 79 89 68Q86 96 50 118"/>'
	if i == 3:
		return '<path stroke="#005941" stroke-width="9" d="M37 118L44 90M45 83L51 55M52 48L57 19"/><path fill="#007455" d="M48 62Q10 58 14 32Q31 37 48 62M49 66Q68 33 90 41Q81 61 49 66M43 85Q71 68 85 96Q57 94 43 85M43 85Q10 97 8 64Q27 67 43 85"/>'
	var n: int = [5, 3, 12][i]
	for j in n:
		var color: String = ["#b92030", "#443278", "#c56713"][i]
		var w: int = [16, 12, 6][i]
		s += '<ellipse transform="rotate(%d 51 58)" cx="51" cy="42" rx="%d" ry="20" fill="%s"/>' % [360 * j / n, w, color]
	return s + '<circle cx="51" cy="58" r="10" fill="#f4c84c"/>'


static func texture() -> ImageTexture:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="768" height="768" stroke-linecap="round" stroke-linejoin="round">'
	for i in 12:
		var cell := 35 + i
		svg += '<g transform="translate(%d %d)">' % [cell % 8 * 96, cell / 8 * 128]
		if i < 8:
			svg += '<path d="%s" stroke="%s" stroke-width="6" fill="none"/>' % [NUMBERS[i % 4], "#b32722" if i < 4 else "#07573a"]
		if i < 4:
			svg += _plant(i)
		elif i < 8:
			svg += '<path d="%s" stroke="#172f55" stroke-width="6" fill="none"/>' % SEASONS[i - 4]
		else:
			svg += ANIMALS[i - 8]
		svg += '</g>'
	var img := Image.new()
	var error := img.load_svg_from_string(svg + '</svg>')
	if error != OK:
		push_error("Could not render the bonus tile print sheet")
		return null
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
