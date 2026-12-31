// Only the upward faces of surveyed finishes. Heights are world-space;
// the same IDs also occur on trestles, chests, door panels and roofs.
vec3 timber_wear(int id, vec3 p, vec3 base, float oc, inout float rough) {
    bool boards = finish_id == 6 && id == 171 && abs(p.y + .178) < .004;
    bool top = (finish_id == 70 && id == 1 && p.y > .45 && p.y < 1.23)
        || (finish_id == 1070 && id == 150 && abs(p.y - .761) < .008)
        || (finish_id == 40 && id == 142 && (abs(p.y - .803) < .005 || abs(p.y - 1.013) < .005))
        || ((finish_id == 1 || finish_id == 3) && id == 166 && abs(p.y - .894) < .005)
        || (finish_id == 1001 && id == 150 && abs(p.y - .951) < .005)
        || ((finish_id == 61 || finish_id == 1061) && id == 64 && abs(p.y - .842) < .005)
        || (finish_id == 54 && id == 64 && abs(p.y - .830) < .005);
    if (!boards && !top) return base;

    // The pale boards surrounding the red rug run along the long wall.
    // Vary the colour in broken washes, with a tighter grain along the cut.
    vec2 st = boards ? p.zx : p.xz;
    vec2 wash = texture(grain,st * (boards ? .046 : .124)).ra - .5;
    vec2 fibre = texture(grain,st * vec2(.092,.71) + .055 * wash).ra - .5;
    float tarnish = .79 * wash.x + .43 * wash.y + .36 * fibre.y;
    float rubbed = smoothstep(.015,.305,.87 * wash.y - .44 * fibre.x - .31 * wash.x);
    float soil = smoothstep(.082,.33,tarnish);
    float variation = .19 * fibre.x + .086 * fibre.y;
    if (boards) {
        // Keep the carpet trim (179) and cloth (176) untouched. Under
        // furniture only the baked contact field supplies the footprint.
        float shelter = 1. - smoothstep(.44,.98,oc + .12 * wash.x);
        float row = floor((st.y - 10.) * 1.84);
        float plank = fract(row * .618 + .37) - .5;
        variation += .103 * plank;
        soil = min(1.,soil + shelter * (.63 + .31 * fibre.x));
        rubbed *= 1. - shelter;
    }
    float strength = boards ? 1. : .69;
    vec3 finish = mix(vec3(1.),vec3(.792,.742,.721),soil);
    finish += rubbed * vec3(.123,.107,.076) + vec3(variation);
    rough = clamp(rough + strength * (.092 * soil - .173 * rubbed),.26,.95);
    return base * mix(vec3(1.),finish,strength);
}
