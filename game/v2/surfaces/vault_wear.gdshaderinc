// Exploration stone floors only. Apply to the painted albedo before lighting
// so lamp colour, contact shadows and the actor's moving shadow stay intact.
void vault_wear(vec2 floor_xz, vec4 wall, inout vec3 stone, inout float roughness) {
    // Caverns encode distance to the rock lip in geology. In masonry rooms
    // contacts.r carries occlusion and contacts.a fades towards the void.
    float bank;
    if (lab_id == 46) {
        bank = 1.0 - smoothstep(.06, .70, texture(geology, floor_xz / 64.0).r);
    } else {
        bank = 1.0 - smoothstep(.36, .98, .68 * wall.r + .32 * wall.a);
    }

    // A broad seep and a second, oblique grain break up the mirrored slab
    // atlas without introducing a second set of grout lines.
    vec2 bed = vec2(.82 * floor_xz.x - .57 * floor_xz.y,
                    .57 * floor_xz.x + .82 * floor_xz.y);
    vec4 wash = texture(grain, bed * vec2(.032, .053) + vec2(.27, .11));
    vec4 grit = texture(grain, floor_xz * vec2(.173, .237) + .076 * wash.ar);
    float pores = grit.b - .54;
    float pool = .62 * wash.a + .38 * grit.r + .18 * bank + .15 * pores;
    float damp = smoothstep(.53, .76, pool);
    float oxide = smoothstep(.54, .73, wash.r - .17 * pores + .08 * bank);
    float flecks = smoothstep(.64, .85, grit.b + .17 * (wash.a - .5));

    // Thin broken joints with a pale mineral deposit on just one shoulder.
    // Fade subpixel cuts in the wide camera instead of sharpening their noise.
    float joint = wash.a - .49 + .18 * (grit.a - .5) + .09 * pores;
    float blur = min(.12, fwidth(joint));
    float exposed = smoothstep(.41, .66, grit.r + .27 * (wash.r - .5))
                  * (1.0 - smoothstep(.036, .112, blur));
    float crack = (1.0 - smoothstep(.004, .024 + .45 * blur, abs(joint))) * exposed;
    float salt = (1.0 - smoothstep(.006, .039 + .32 * blur, abs(joint - .042)))
               * exposed * (.39 + .61 * grit.a);

    stone *= 1.0 + .31 * (wash.r - .5) + .24 * (grit.a - .5) + .33 * pores;
    stone *= mix(vec3(1.0), vec3(1.06, .927, .785), oxide);
    stone *= mix(vec3(1.0), vec3(.727, .825, .86), damp);
    stone *= 1.0 - .39 * crack - .145 * flecks;
    stone += vec3(.104, .092, .068) * salt;
    roughness = mix(roughness, .43, damp * (.62 + .32 * grit.a));
    roughness = mix(roughness, .94, max(crack, .67 * salt));
}
