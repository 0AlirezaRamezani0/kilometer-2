class_name GauntletPropData
extends RefCounted

## Measured on-road prop geometry (scaled track metres, spline centreline
## coordinates), from vertical-ray audits against the GLB art
## (qa/probe_ramps_centre.gd, qa/probe_crates_fine.gd). The previous build
## shipped these visuals with NO colliders, so cars drove through crate
## stacks and ramp walls. The collision builder turns this data into box
## colliders for crates and prism colliders for ramps; AiRaceDriver keeps
## a matching avoidance table (PROP_OBSTACLES) so the AI field steers
## around the vertical faces instead of stopping dead on them.

## Solid crate stacks: [s0, s1, lat0, lat1, height_above_profile]
const CRATES: Array = [
	[152.299322, 162.214576, 1.525424, 4.067797, 2.20678],
	[517.892542, 520.689153, -5.084746, -2.79661, 2.20678],
	[517.892542, 520.689153, 2.033898, 4.322034, 2.20678],
	[913.485763, 923.401017, 2.288136, 4.322034, 2.20678],
	[969.672203, 970.94339, -2.79661, -0.508475, 1.189831],
	[973.485763, 978.062034, -1.016949, 1.271186, 2.369492],
	[980.604407, 986.706102, -2.033898, 1.016949, 2.369492],
]

## Descending ramps (vertical face toward the approaching driver at s0,
## slope down to road level at s1): [s_face, s_end, lat0, lat1, face_height]
const RAMPS_DESC: Array = [
	[525.926441, 535.180678, -4.169492, 3.457627, 1.444068],
]

## Ascending jump ramp (drivable slope up from s_base, vertical drop at
## s_top): [s_base, s_top, lat0, lat1, top_height]
const RAMPS_ASC: Array = [
	[0.062034, 6.468814, 1.118644, 3.457627, 1.220339],
	[136.53661, 143.045085, -2.644068, 1.932203, 0.874576],
	[219.417966, 229.180678, -3.457627, 4.169492, 1.444068],
	[260.909492, 268.841695, -1.118644, 1.932203, 1.342373],
	[401.14678, 408.468814, -2.644068, 1.932203, 0.854237],
	[506.299322, 515.960339, -4.169492, 3.457627, 1.444068],
	[629.14678, 639.621356, 1.118644, 3.457627, 1.210169],
	[771.519661, 781.384068, -4.169492, 1.932203, 1.688136],
	[897.316271, 910.33322, -4.169492, 3.457627, 1.566102],
	[999.316271, 1007.14678, -1.118644, 1.118644, 1.311864],
]
