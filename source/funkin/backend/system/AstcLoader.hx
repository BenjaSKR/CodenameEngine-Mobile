package funkin.backend.system;

import flixel.FlxG;
import lime.utils.Assets as LimeAssets;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.textures.RectangleTexture;
import openfl.geom.Rectangle;
import openfl.utils._internal.UInt8Array;

/**
 * Carga texturas ASTC (.astc) directo a la GPU, sin pasar por RAM.
 *
 * Convencion: `imagen.astc` REEMPLAZA a `imagen.png`. El resto del engine sigue pidiendo "imagen.png";
 * Assets.getBitmapData llama a `AstcLoader.load("...imagen.png")`, que busca `...imagen.astc`.
 * Si no existe (o el dispositivo no soporta ASTC, o la textura es mas grande que el limite de la GPU)
 * devuelve null y se carga el PNG de siempre.
 *
 * Formato esperado: archivo `.astc` de astcenc (cabecera de 16 bytes), LDR LINEAL (`-cl`) y con el
 * color YA PREMULTIPLICADO por el alpha (lo hace tools/png_to_astc.py), igual que los PNG en OpenFL.
 */
@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display3D.textures.RectangleTexture)
class AstcLoader {
	static var __supportChecked:Bool = false;
	static var __supported:Bool = false;
	static var __maxTextureSize:Int = 0;

	/**
	 * Intenta cargar `id` (un `.png`) desde su `.astc` hermano.
	 * @return El BitmapData ya subido a la GPU, o null si hay que usar el PNG.
	 */
	public static function load(id:String):BitmapData {
		#if (lime && !flash)
		if (id == null || id.length < 5) return null;
		if (id.substr(id.length - 4).toLowerCase() != ".png") return null;

		var context:Context3D = (FlxG.stage != null) ? FlxG.stage.context3D : null;
		if (context == null) return null;
		if (!__isSupported(context)) return null;

		var astcId:String = id.substr(0, id.length - 4) + ".astc";
		if (!openfl.utils.Assets.exists(astcId)) return null;

		try {
			var bytes = LimeAssets.getBytes(astcId);
			if (bytes == null || bytes.length < 16) return null;

			// Cabecera: magic 13 AB A1 5C, bloque x/y/z, dimensiones x/y/z (3 bytes little endian cada una)
			if (bytes.get(0) != 0x13 || bytes.get(1) != 0xAB || bytes.get(2) != 0xA1 || bytes.get(3) != 0x5C) {
				trace('[ASTC] "$astcId" no es un archivo .astc valido, se usa el PNG.');
				return null;
			}

			var bx:Int = bytes.get(4);
			var by:Int = bytes.get(5);
			var bz:Int = bytes.get(6);
			var w:Int = bytes.get(7) | (bytes.get(8) << 8) | (bytes.get(9) << 16);
			var h:Int = bytes.get(10) | (bytes.get(11) << 8) | (bytes.get(12) << 16);

			var glFormat:Int = __glFormatFor(bx, by);
			if (bz != 1 || glFormat < 0 || w <= 0 || h <= 0) {
				trace('[ASTC] "$astcId" tiene un formato no soportado (${bx}x${by}x${bz}), se usa el PNG.');
				return null;
			}

			var dataSize:Int = Std.int((w + bx - 1) / bx) * Std.int((h + by - 1) / by) * 16;
			if (bytes.length - 16 < dataSize) {
				trace('[ASTC] "$astcId" esta incompleto o corrupto, se usa el PNG.');
				return null;
			}

			if (w > __maxTextureSize || h > __maxTextureSize) {
				trace('[ASTC] "$astcId" mide ${w}x${h} y esta GPU solo admite texturas de hasta $__maxTextureSize. Reduce la imagen antes de convertirla.');
				return null;
			}

			var gl = context.gl;
			gl.getError(); // limpia errores anteriores para no confundirlos con los nuestros

			// Se crea 1x1 para que OpenFL no reserve memoria RGBA del tamano completo; luego se reemplaza por la comprimida.
			var texture:RectangleTexture = context.createRectangleTexture(1, 1, Context3DTextureFormat.BGRA, false);
			texture.__width = w;
			texture.__height = h;
			texture.__format = glFormat;
			texture.__internalFormat = glFormat;

			context.__bindGLTexture2D(texture.__textureID);
			var raw:haxe.io.Bytes = bytes;
			gl.compressedTexImage2D(texture.__textureTarget, 0, glFormat, w, h, 0, new UInt8Array(raw, 16, dataSize));
			context.__bindGLTexture2D(null);

			if (gl.getError() != 0) {
				trace('[ASTC] La GPU rechazo "$astcId", se usa el PNG.');
				texture.dispose();
				return null;
			}

			var bitmap:AstcBitmapData = new AstcBitmapData(0, 0, true, 0);
			bitmap.__fromAstcTexture(texture, w, h);
			return bitmap;
		} catch (e) {
			trace('[ASTC] Error cargando "$astcId": $e. Se usa el PNG.');
		}
		#end
		return null;
	}

	#if (lime && !flash)
	static function __isSupported(context:Context3D):Bool {
		if (__supportChecked) return __supported;
		__supportChecked = true;
		__supported = false;
		try {
			var gl = context.gl;
			var exts:Array<String> = gl.getSupportedExtensions();
			if (exts != null) {
				for (e in exts) {
					if (e != null && e.indexOf("texture_compression_astc_ldr") >= 0) {
						__supported = true;
						break;
					}
				}
			}
			var max:Int = gl.getParameter(gl.MAX_TEXTURE_SIZE);
			__maxTextureSize = max > 0 ? max : 4096;
		} catch (e) {
			__supported = false;
		}
		trace('[ASTC] Soporte ASTC: $__supported (textura maxima: $__maxTextureSize)');
		return __supported;
	}
	#end

	// COMPRESSED_RGBA_ASTC_{bloque}_KHR = 0x93B0 + indice
	static function __glFormatFor(bx:Int, by:Int):Int {
		return switch (bx * 100 + by) {
			case 404: 0x93B0;
			case 504: 0x93B1;
			case 505: 0x93B2;
			case 605: 0x93B3;
			case 606: 0x93B4;
			case 805: 0x93B5;
			case 806: 0x93B6;
			case 808: 0x93B7;
			case 1005: 0x93B8;
			case 1006: 0x93B9;
			case 1008: 0x93BA;
			case 1010: 0x93BB;
			case 1210: 0x93BC;
			case 1212: 0x93BD;
			default: -1;
		}
	}
}

/**
 * BitmapData que solo vive en la GPU (sin copia en RAM), respaldado por una textura ASTC.
 * Parecido a OptimizedBitmapData, pero la textura ya viene hecha.
 */
@:access(openfl.display3D.textures.TextureBase)
class AstcBitmapData extends BitmapData {
	@:noCompletion public function __fromAstcTexture(texture:RectangleTexture, w:Int, h:Int):Void {
		#if (lime && !flash)
		width = w;
		height = h;
		rect = new Rectangle(0, 0, w, h);

		__textureWidth = w;
		__textureHeight = h;

		__texture = texture;
		__textureContext = texture.__textureContext;

		image = null;
		readable = false;
		__isValid = true;
		#end
	}

	// No hay imagen en CPU: no se puede crear una superficie de Cairo.
	@SuppressWarnings("checkstyle:Dynamic")
	@:dox(hide) public override function getSurface():#if lime lime.graphics.cairo.CairoImageSurface #else Dynamic #end {
		return null;
	}
}
