package funkin.backend.system;

import flixel.FlxCamera;
import flixel.FlxG;

/**
 * Pantalla completa "real" en movil, estilo FNF Mobile, SIN romper mods.
 *
 * El mundo del juego sigue midiendo FlxG.width x FlxG.height (1280x720): HUD, notas, scripts y coordenadas
 * de los mods no cambian. Lo unico que se hace es AGRANDAR la camara del stage (camGame) con el mismo factor en ancho
 * y alto (como 'cover'), centrada: el stage llena la pantalla igual que el original, sin deformarse. Se recorta un poco
 * arriba y abajo; el HUD y las notas (otras camaras) no se tocan.
 *
 * Solo Android 9 o superior; en iOS y Android viejo queda como antes (barras negras).
 */
class WideScreen {
	/** Relacion maxima de pantalla que se rellena (20:9, igual que el FNF oficial). */
	public static var maxAspect:Float = 20 / 9;

	static var cam:FlxCamera = null;
	static var hooked:Bool = false;

	/** Pixeles de juego extra (sumando los dos lados) que caben en esta pantalla. */
	public static var extraWidth(default, null):Float = 0;

	public static function isEnabled():Bool {
		#if android
		try {
			var v:Float = Std.parseFloat(Std.string(lime.system.System.platformVersion).split(".")[0]);
			return !Math.isNaN(v) && v >= 9;
		} catch (e) {
			return false;
		}
		#else
		return false;
		#end
	}

	/** Registra la camara del stage para que se ensanche. Llamar al crear PlayState. */
	public static function track(camera:FlxCamera):Void {
		cam = camera;
		if (!hooked) {
			hooked = true;
			FlxG.signals.gameResized.add((_, _) -> refresh());
		}
		refresh();
	}

	/** Deja de seguir la camara (al salir de PlayState) y la restaura. */
	public static function untrack():Void {
		if (cam != null && cam.exists) reset(cam);
		cam = null;
	}

	public static function refresh():Void {
		if (cam == null || !cam.exists || FlxG.stage == null || FlxG.scaleMode == null) return;
		if (!isEnabled()) return;

		var scaleX:Float = FlxG.scaleMode.scale.x;
		if (scaleX <= 0) return;

		var visible:Float = FlxG.stage.stageWidth / scaleX; // ancho visible en unidades de juego
		var maxWidth:Float = FlxG.height * maxAspect;
		extraWidth = Math.max(0, Math.min(visible, maxWidth) - FlxG.width);
		extraWidth = Math.floor(extraWidth / 2) * 2;

		var m:Float = (FlxG.width + extraWidth) / FlxG.width;
		cam.flashSprite.scaleX = cam.flashSprite.scaleY = m;
	}

	static function reset(c:FlxCamera):Void {
		extraWidth = 0;
		c.flashSprite.scaleX = c.flashSprite.scaleY = 1;
	}
}
