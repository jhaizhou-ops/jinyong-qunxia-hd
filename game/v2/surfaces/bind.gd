extends RefCounted
## Three fixed colour programs share the same depth and shadow pair.
const BASE := "res://v2/surfaces/"
const PATHS := {"surface_main":"main", "surface_aux":"depth/aux", "surface_shadow":"depth/shadow"}
const PROFILES := {
    "res://world/s014":14,
    "res://world/s021":21,
    "res://world/s050":50,
    "res://world_dragon/s021":1021,
    "res://world/s001":1,
    "res://world/s004":4,
    "res://world/s008":8,
    "res://world/s022":22,
    "res://world/s032":32,
    "res://world/s040":40,
    "res://world/s044":44,
    "res://world/s056":56,
    "res://world/s061":61,
    "res://world/s062":62,
    "res://world/s063":63,
    "res://world/s067":67,
    "res://world/s075":75,
    "res://world/s077":77,
    "res://world/s080":80,
    "res://world_dragon/s001":1001,
    "res://world_dragon/s032":1032,
    "res://world_dragon/s061":1061,
    "res://world/s000":0,
    "res://world/s002":2,
    "res://world/s003":3,
    "res://world/s006":6,
    "res://world/s009":9,
    "res://world/s016":16,
    "res://world/s017":17,
    "res://world/s051":51,
    "res://world/s069":69,
    "res://world/s071":71,
    "res://world/s073":73,
    "res://world/s076":76,
    "res://world/s078":78,
    "res://world_dragon/s002":1002,
    "res://world_dragon/s003":1003,
    "res://world/s005":5,
    "res://world/s007":7,
    "res://world/s010":10,
    "res://world/s013":13,
    "res://world/s018":18,
    "res://world/s041":41,
    "res://world/s042":42,
    "res://world/s065":65,
    "res://world/s066":66,
    "res://world/s072":72,
    "res://world/s074":74,
    "res://world/s079":79,
    "res://world/s082":82,
    "res://world/s083":83,
    "res://world_dragon/s005":1005,
    "res://world_dragon/s018":1018,
    "res://world_dragon/s065":1065,
    "res://world_dragon/s074":1074,
    "res://world_dragon/s079":1079,
    "res://world_dragon/s082":1082,
    "res://world_dragon/s083":1083,
    "res://world_dragon/s084":1084,
    "res://world_dragon/s085":1085,
    "res://world/s011":11,
    "res://world/s060":60,
    "res://world_dragon/s017":1017,
    "res://world_dragon/s060":1060,
    "res://world/s012":12,
    "res://world/s019":19,
    "res://world/s025":25,
    "res://world/s026":26,
    "res://world/s028":28,
    "res://world/s033":33,
    "res://world/s038":38,
    "res://world/s047":47,
    "res://world/s053":53,
    "res://world/s054":54,
    "res://world/s064":64,
    "res://world/s068":68,
    "res://world/s081":81,
    "res://world_dragon/s000":1000,
    "res://world_dragon/s009":1009,
    "res://world_dragon/s016":1016,
    "res://world_dragon/s038":1038,
    "res://world_dragon/s068":1068,
    "res://world_dragon/s071":1071,
    "res://world_dragon/s073":1073,
    "res://world_dragon/s077":1077,
    "res://world_dragon/s078":1078,
    "res://world_dragon/s080":1080,
    "res://world_dragon/s081":1081,
    "res://world_dragon/s093":1093,
    "res://world_dragon/s099":1099,
    "res://world_dragon/s100":1100,
    "res://world_dragon/s008":1008,
    "res://world_dragon/s012":1012,
    "res://world_dragon/s025":1025,
    "res://world_dragon/s028":1028,
    "res://world_dragon/s040":1040,
    "res://world_dragon/s047":1047,
    "res://world_dragon/s052":1052,
    "res://world_dragon/s054":1054,
    "res://world_dragon/s057":1057,
    "res://world_dragon/s059":1059,
    "res://world_dragon/s069":1069,
    "res://world_dragon/s092":1092,
    "res://world_dragon/s094":1094,
    "res://world_dragon/s095":1095,
    "res://world_dragon/s097":1097,
    "res://world_dragon/s098":1098,
    "res://world_dragon/s102":1102,
    "res://world_dragon/s103":1103,
    "res://world_dragon/s104":1104,
    "res://world_dragon/s105":1105,
    "res://world/s037":37,
    "res://world/s048":48,
    "res://world/s049":49,
    "res://world/s055":55,
    "res://world/s059":59,
    "res://world/s029":29,
    "res://world/s039":39,
    "res://world/s043":43,
    "res://world/s045":45,
    "res://world/s030":30,
    "res://world/s034":34,
    "res://world/s035":35,
    "res://world/s023":23, "res://world/s024":24,
    "res://world/s020":20, "res://world/s027":27,
    "res://world/s070":70, "res://world/s036":36, "res://world/s052":52,
    "res://world/s046":46, "res://world/s015":15, "res://world/s031":31,
    "res://world/s057":57, "res://world/s058":58, "res://world_dragon/s070":1070,
    "res://world_dragon/s075":1075
}
# A unique paint table can use the same billboard and atlas geometry.
# These maps describe both colour and depth pass conventions.
const GEOMETRY := {
    1021:1070,
    14:14,
    21:1070,
    50:1070,
    1:1070,
    1001:1070,
    1032:1070,
    1061:58,
    22:22,
    32:1070,
    4:4,
    40:1070,
    44:44,
    56:58,
    61:58,
    62:58,
    63:58,
    67:4,
    75:52,
    77:1070,
    8:1070,
    80:1070,
    0:1070,
    1002:1070,
    1003:1070,
    16:1070,
    17:1070,
    2:1070,
    3:1070,
    51:51,
    6:1070,
    69:1070,
    71:1070,
    73:1070,
    76:1070,
    78:1070,
    9:1070,
    10:5,
    1005:5,
    1018:5,
    1065:5,
    1074:5,
    1079:5,
    1082:5,
    1083:5,
    1084:5,
    1085:5,
    13:5,
    18:5,
    41:5,
    42:46,
    5:5,
    65:5,
    66:5,
    7:5,
    72:5,
    74:5,
    79:5,
    82:5,
    83:5,
    1017:1070,
    1060:1070,
    11:36,
    60:20,
    12:1070,
    19:1070,
    25:1070,
    26:1070,
    28:1070,
    33:1070,
    38:36,
    47:36,
    53:1070,
    54:36,
    64:58,
    1000:1070,
    1009:1070,
    1016:1070,
    1038:1070,
    1068:1070,
    1071:1070,
    1073:1070,
    1077:1070,
    1078:1070,
    1080:36,
    1081:36,
    1093:1070,
    1099:1070,
    1100:1070,
    68:1070,
    81:36,
    1008:1070,
    1012:1070,
    1025:1070,
    1028:1070,
    1040:1070,
    1047:1070,
    1052:1070,
    1054:1070,
    1057:1070,
    1059:1070,
    1069:1070,
    1092:1070,
    1094:1070,
    1095:1070,
    1097:1070,
    1098:1070,
    1102:1070,
    1103:1070,
    1104:1070,
    1105:1070,
    37:36,
    48:31,
    49:20,
    55:58,
    59:58,
    29:31,
    39:20,
    43:31,
    45:20,
    30:20,
    34:31,
    35:20,
    23:20, 24:20, 27:31, 57:58, 1075:1070}
const YARDS := {
    25:[Vector4(-100,16.5,14,46.5),Vector4(23,28,39,44)],
    26:[Vector4(-100,10.5,26.5,46.5),Vector4(23,28,39,44)],
    28:[Vector4(-100,-100,32.25,22.5),Vector4(23,28,39,44)],
    33:[Vector4(14,11,48,39),Vector4(23,28,39,44)],
    53:[Vector4(16,15,34,24),Vector4(14,19,37,41)],
    64:[Vector4(13,14,31,22),Vector4(14,19,37,41)],
    55:[Vector4(11,-100,47,31),Vector4(14,19,37,41)],
    59:[Vector4(13,14,31,22),Vector4(14,19,37,41)],
    57:[Vector4(-100,12,26,47), Vector4(14,19,37,41)],
    27:[Vector4(10.87,17.155,25.13,38.845), Vector4(24,28,47,49)]
}
# Only the colour pass aliases the mutually exclusive cave/outdoor samplers.
const CAVE_SLOTS := {
    "lightField":"inlay", "fern":"atlas0", "details":"atlas1",
    "geology":"atlas2", "bedrock":"meadowMap", "soil":"brocadePaint",
    "statue":"muralPaint", "rush":"joineryPaint", "quilt":"bandsPaint",
}
static var programs := {}
static var palettes := {}
static var tables := {}
static var gardens := {}

static func _garden_data(profile:int) -> Dictionary:
    if gardens.is_empty():
        var specs=JSON.parse_string(FileAccess.get_file_as_string(BASE+"gardens.json"))
        for key in specs:
            var g=specs[key]
            var tiles:=PackedVector4Array()
            tiles.resize(32)
            for kind in g.petal_tiles:
                var t=g.petal_tiles[kind]
                tiles[int(kind)-130]=Vector4(t[0],t[1],t[2],t[3])
            var window=g.flower_window
            gardens[int(key)]={
                "petal_uv":tiles, "petal_count":g.petal_tiles.size(),
                "flower_replacement":int(g.flower_replacement),
                "flower_window":Vector4(window[0],window[1],window[2],window[3]),
                "garden_box":Vector4(g.hallBox[0],g.hallBox[1],g.hallBox[2],g.hallBox[3]),
                "garden_feather":Vector2(g.hallFeather[0],g.hallFeather[1]),
                "garden_strip":Vector4(g.yardX[0],g.yardX[1],g.yardX[2],g.yardX[3]),
                "garden_fog":Vector4(g.fogEdge[0],g.fogEdge[1],g.fogEdge[2],g.fogEdge[3]),
                "garden_haze":float(g.fogStrength),
                "path_color":Vector3(g.path_color[0],g.path_color[1],g.path_color[2]),
                "path_extent":Vector4(g.path_extent[0],g.path_extent[1],g.path_extent[2],g.path_extent[3]),
                "path_center":float(g.path_center),
                "path_edge":Vector2(g.path_edge[0],g.path_edge[1])
            }
    return gardens.get(profile,{})


# Tighter ground brush scale. The contact map remains in world coordinates.
const GROUND_DENSITY := {20:0.191, 22:0.183, 23:0.184, 24:0.199, 29:0.182, 30:0.205, 34:0.191, 35:0.174, 37:0.192, 38:0.186, 43:0.197, 45:0.192, 47:0.187, 48:0.201, 49:0.206, 51:0.218, 54:0.187, 57:0.234, 60:0.158, 1060:0.158}
static func _parameters(profile:int) -> Dictionary:
    if tables.has(profile): return tables[profile]
    if palettes.is_empty():
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(BASE+"palette.json"))
        if not parsed is Dictionary: return {}
        palettes = parsed
    if not palettes.has(str(profile)): return {}
    var params:Dictionary = palettes[str(profile)]
    var data := {}
    var keys := ["recipe","pigment","windowUV"]
    var defaults := [Vector4(0,0,.82,0),Vector4(1,1,1,0),Vector4(0,0,1,1)]
    for i in 3:
        var values := PackedVector4Array()
        values.resize(256)
        values.fill(defaults[i])
        var j := i*4
        for k in params:
            var a:Array = params[k]
            values[int(k)] = Vector4(a[j],a[j+1],a[j+2],a[j+3])
        if i==1 and GROUND_DENSITY.has(profile):
            var turf:=values[4]
            turf.w=GROUND_DENSITY[profile]
            values[4]=turf
        data[keys[i]] = values
    data.lawn_tint = Vector3(.595,.829,.724) if profile==36 else Vector3(.68,.762,.658)
    data.path_edge = Vector2(.211,.761)
    if profile in [81,1080,1081]:
        data.lawn_tint = Vector3(.765,.855,.737)
    if profile==1099:
        data.lawn_tint = Vector3(.53,.921,.702)
    if profile==1100:
        data.lawn_tint = Vector3(.655,.844,.607)
    if profile==1075:
        data.lawn_tint = Vector3(.674,.787,.725)
        data.path_edge = Vector2(.18,.68)
    data.painted_style = profile in [31,42,46,58]
    data.laid_stone = profile!=70
    if YARDS.has(profile):
        data.hallBox=YARDS[profile][0]
        data.yardX=YARDS[profile][1]
    tables[profile] = data
    return data

# All courtyard palettes share the same 1070 card layout. The compact
# program omits the masonry, triplanar cliff and river paint branches.
const COURTS := [1002,1008,1012,1025,1028,1040,1047,1052,1054,1057,1069,1075,1095,1097,1098,1102,1103,1104,1105]
static func color_path(profile:int) -> String:
    if profile in COURTS:return BASE+"courtyard.gdshader"
    return BASE+("interior" if GEOMETRY.get(profile,profile) in [4,5,14,15,46] else "main")+".gdshader"

static func apply(m:ShaderMaterial, name:String, source:String, lite:bool) -> bool:
    if not PATHS.has(name) or not PROFILES.has(source): return false
    var profile:int = PROFILES[source]
    var path := color_path(profile) if name=="surface_main" else BASE+str(PATHS[name])+".gdshader"
    if not programs.has(path):
        var shader := load(path) as Shader
        if shader==null: return false
        programs[path] = shader
    var params := _parameters(profile) if name=="surface_main" else {}
    if name=="surface_main" and params.is_empty(): return false
    m.shader = programs[path]
    _set_geometry(m,name,profile,lite)
    for key in params:
        m.set_shader_parameter(key,params[key])
    var garden := _garden_data(profile)
    for key in garden:
        m.set_shader_parameter(key,garden[key])
    return true

static func _set_geometry(m:ShaderMaterial, name:String, profile:int, lite:bool) -> void:
    m.set_shader_parameter("lab_id",GEOMETRY.get(profile,profile))
    m.set_shader_parameter("lab_lite",lite)
    if name=="surface_main":m.set_shader_parameter("finish_id",profile)
    if profile in [56,61,62,63,1061]:
        m.set_shader_parameter("river_board",float(profile%1000))
    if name!="surface_shadow":
        if profile in [4,67]:m.set_shader_parameter("reflection_clip",Vector2(-.195,0.))
        if profile in [32,1032]:m.set_shader_parameter("reflection_clip",Vector2(-.269,1.))
        if profile in [56,61,62,63,1061]:m.set_shader_parameter("reflection_clip",Vector2(-.27745,0.))
        if profile in [22,40,44]:m.set_shader_parameter("reflection_clip",Vector2(-.43144,0.))
        if profile in [21,1021]:m.set_shader_parameter("reflection_clip",Vector2(-.23744,0.))
        if profile==75:m.set_shader_parameter("reflection_clip",Vector2(-.371,0.))
        if profile in [1,8,77,80,1001]:m.set_shader_parameter("reflection_clip",Vector2(-.27744368465,0.))
    if profile in [42,46] and name=="surface_main":
        m.set_meta("ua",CAVE_SLOTS)
    elif m.has_meta("ua") and m.get_meta("ua")==CAVE_SLOTS:
        m.remove_meta("ua")

# Lazy even on mobile. A single immutable texture per visited profile replaces
# the three indexed vec4[256] uniforms. Every sheet keeps its ordinary name, so
# a live switch in either direction finds the art already bound.
static var safe_palettes := {}

static func apply_safe(m:ShaderMaterial, source:String, lite:bool) -> bool:
    if not PROFILES.has(source): return false
    var profile:int = PROFILES[source]
    var path := BASE+"safe.gdshader"
    if not programs.has(path):
        var shader := load(path) as Shader
        if shader == null: return false
        programs[path] = shader
    var data := _parameters(profile)
    if data.is_empty(): return false
    if not safe_palettes.has(profile):
        var rows:PackedVector4Array = data.recipe.duplicate()
        rows.append_array(data.pigment)
        rows.append_array(data.windowUV)
        var image := Image.create_from_data(256,3,false,Image.FORMAT_RGBAF,rows.to_byte_array())
        safe_palettes[profile] = ImageTexture.create_from_image(image)
    m.shader = programs[path]
    _set_geometry(m,"surface_main",profile,lite)
    m.set_shader_parameter("safe_palette",safe_palettes[profile])
    for key in data:
        if key not in ["recipe","pigment","windowUV"]:m.set_shader_parameter(key,data[key])
    var garden := _garden_data(profile)
    for key in garden:
        m.set_shader_parameter(key,garden[key])
    return true
