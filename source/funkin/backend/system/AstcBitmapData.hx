package funkin.backend.system;

import openfl.display.BitmapData;
import openfl.display3D.textures.RectangleTexture;
import openfl.geom.Rectangle;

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
