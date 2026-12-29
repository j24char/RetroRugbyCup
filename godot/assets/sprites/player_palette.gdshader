shader_type canvas_item;
render_mode unshaded;

uniform vec4 outline_color : source_color = vec4(0.10, 0.12, 0.16, 1.0);
uniform vec4 outline_highlight : source_color = vec4(0.35, 0.39, 0.43, 1.0);
uniform vec4 skin_shadow : source_color = vec4(0.48, 0.30, 0.20, 1.0);
uniform vec4 skin_base : source_color = vec4(0.76, 0.52, 0.36, 1.0);
uniform vec4 skin_highlight : source_color = vec4(0.93, 0.73, 0.54, 1.0);
uniform vec4 hair_shadow : source_color = vec4(0.06, 0.05, 0.05, 1.0);
uniform vec4 hair_base : source_color = vec4(0.18, 0.12, 0.10, 1.0);
uniform vec4 hair_highlight : source_color = vec4(0.34, 0.24, 0.17, 1.0);
uniform vec4 facial_hair_shadow : source_color = vec4(0.06, 0.05, 0.05, 1.0);
uniform vec4 facial_hair_base : source_color = vec4(0.18, 0.12, 0.10, 1.0);
uniform vec4 facial_hair_highlight : source_color = vec4(0.34, 0.24, 0.17, 1.0);
uniform vec4 shirt_primary_shadow : source_color = vec4(0.05, 0.08, 0.15, 1.0);
uniform vec4 shirt_primary_base : source_color = vec4(0.12, 0.20, 0.38, 1.0);
uniform vec4 shirt_primary_highlight : source_color = vec4(0.31, 0.40, 0.61, 1.0);
uniform vec4 shirt_secondary_shadow : source_color = vec4(0.55, 0.55, 0.55, 1.0);
uniform vec4 shirt_secondary_base : source_color = vec4(0.78, 0.78, 0.75, 1.0);
uniform vec4 shirt_secondary_highlight : source_color = vec4(0.98, 0.97, 0.88, 1.0);
uniform vec4 shorts_shadow : source_color = vec4(0.04, 0.06, 0.11, 1.0);
uniform vec4 shorts_base : source_color = vec4(0.09, 0.13, 0.21, 1.0);
uniform vec4 shorts_highlight : source_color = vec4(0.21, 0.27, 0.37, 1.0);
uniform vec4 socks_shadow : source_color = vec4(0.55, 0.55, 0.55, 1.0);
uniform vec4 socks_base : source_color = vec4(0.86, 0.86, 0.82, 1.0);
uniform vec4 boots_shadow : source_color = vec4(0.04, 0.04, 0.05, 1.0);
uniform vec4 boots_base : source_color = vec4(0.16, 0.14, 0.12, 1.0);
uniform vec4 ball_shadow : source_color = vec4(0.38, 0.20, 0.08, 1.0);
uniform vec4 ball_base : source_color = vec4(0.72, 0.48, 0.20, 1.0);
uniform vec4 ball_highlight : source_color = vec4(0.94, 0.76, 0.42, 1.0);
uniform int hair_style = 1;
uniform int facial_hair = 0;

vec4 ramp_color(int shade, vec4 shadow, vec4 base, vec4 highlight) {
	if (shade == 0) {
		return shadow;
	}
	if (shade == 1) {
		return base;
	}
	return highlight;
}

void fragment() {
	vec4 indexed = texture(TEXTURE, UV);
	int palette_index = int(floor(indexed.a * 255.0 + 0.5));
	if (palette_index == 0) {
		COLOR = vec4(0.0);
	} else if (palette_index == 1) {
		COLOR = outline_color;
	} else if (palette_index == 2) {
		COLOR = outline_highlight;
	} else if (palette_index >= 3 && palette_index <= 11) {
		int style = (palette_index - 3) / 3 + 1;
		if (style == 1 || style == hair_style) {
			COLOR = ramp_color((palette_index - 3) % 3, hair_shadow, hair_base, hair_highlight);
		} else {
			// Unselected hairstyle pixels sit inside the face: show skin, never a hole.
			COLOR = skin_base;
		}
	} else if (palette_index >= 12 && palette_index <= 17) {
		int style = (palette_index - 12) / 3 + 1;
		if (style == facial_hair) {
			COLOR = ramp_color((palette_index - 12) % 3, facial_hair_shadow, facial_hair_base, facial_hair_highlight);
		} else {
			// Unselected facial-hair pixels sit inside the face: show skin, never a hole.
			COLOR = skin_base;
		}
	} else if (palette_index >= 18 && palette_index <= 20) {
		COLOR = ramp_color(palette_index - 18, skin_shadow, skin_base, skin_highlight);
	} else if (palette_index >= 21 && palette_index <= 23) {
		COLOR = ramp_color(palette_index - 21, shirt_primary_shadow, shirt_primary_base, shirt_primary_highlight);
	} else if (palette_index >= 24 && palette_index <= 26) {
		COLOR = ramp_color(palette_index - 24, shirt_secondary_shadow, shirt_secondary_base, shirt_secondary_highlight);
	} else if (palette_index >= 27 && palette_index <= 29) {
		COLOR = ramp_color(palette_index - 27, shorts_shadow, shorts_base, shorts_highlight);
	} else if (palette_index == 30) {
		COLOR = socks_shadow;
	} else if (palette_index == 31) {
		COLOR = socks_base;
	} else if (palette_index == 32) {
		COLOR = boots_shadow;
	} else if (palette_index == 33) {
		COLOR = boots_base;
	} else if (palette_index >= 34 && palette_index <= 36) {
		COLOR = ramp_color(palette_index - 34, ball_shadow, ball_base, ball_highlight);
	} else {
		COLOR = vec4(0.0);
	}
}
