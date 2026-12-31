extends RefCounted
## Headers are per frame, even for a concatenated bank. A truncated or
## mismatched index must fail here instead of decoding an adjacent picture.
static func decode(image:Image, data:PackedByteArray) -> Error:
	if data.size()<12:return ERR_FILE_CORRUPT
	if data.decode_u32(0)==0x46464952 and data.decode_u32(8)==0x50424557:
		if data.decode_u32(4)+8!=data.size():return ERR_FILE_CORRUPT
		return image.load_webp_from_buffer(data)
	if data.decode_u32(0)==0x474e5089:return image.load_png_from_buffer(data)
	return ERR_FILE_UNRECOGNIZED
