shader_type spatial;
render_mode unshaded, blend_mix, cull_back;

// Quadrillage de mesures sur les blocs : traits fins tous les 1 m, traits marqués tous les 5 m.
// Aligné sur le monde : les lignes se raccordent d'un bloc à l'autre.

uniform bool actif = true;
uniform float pas = 1.0;
uniform int tous_les = 5;
uniform vec4 couleur : source_color = vec4(1.0, 1.0, 1.0, 0.22);
uniform vec4 couleur_marquee : source_color = vec4(1.0, 1.0, 1.0, 0.6);
uniform float epaisseur = 1.0;

varying vec3 pos_monde;
varying vec3 normale_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Force d'une ligne pour une coordonnée : 1 sur la ligne, 0 loin d'elle.
float ligne(float c, float p) {
	float x = c / p;
	float largeur = max(fwidth(x), 0.0001) * epaisseur;
	float d = abs(fract(x - 0.5) - 0.5);
	return 1.0 - smoothstep(0.0, largeur, d);
}

void fragment() {
	if (!actif) {
		discard;
	}
	vec3 n = abs(normale_monde);
	vec2 c;
	if (n.y >= n.x && n.y >= n.z) {
		c = pos_monde.xz;
	} else if (n.x >= n.z) {
		c = pos_monde.zy;
	} else {
		c = pos_monde.xy;
	}
	float fin = max(ligne(c.x, pas), ligne(c.y, pas));
	float large = max(ligne(c.x, pas * float(tous_les)), ligne(c.y, pas * float(tous_les)));
	float a = max(fin * couleur.a, large * couleur_marquee.a);
	if (a < 0.01) {
		discard;
	}
	ALBEDO = mix(couleur.rgb, couleur_marquee.rgb, large);
	ALPHA = a;
}
