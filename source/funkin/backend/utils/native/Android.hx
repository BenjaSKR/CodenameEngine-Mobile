package funkin.backend.utils.native;

#if android
import lime.system.JNI;

// @:keep: los scripts de los mods lo buscan por nombre (Type.resolveClass), si no el compilador lo elimina.
@:keep
class Android
{
	static var __wpFn:Dynamic = null;

	/** Ruta de una copia (JPEG) del fondo de pantalla del telefono, o null si no hay permiso/acceso. */
	public static function getWallpaperPath():String
	{
		try
		{
			if (__wpFn == null)
				__wpFn = JNI.createStaticMethod("com/benjitaskr/lol/WallpaperUtil", "getPath", "()Ljava/lang/String;");
			var p:String = __wpFn();
			return (p == null || p == "") ? null : p;
		}
		catch (e:Dynamic) {}
		return null;
	}

	public static function hasWallpaperAccess():Bool
		return getWallpaperPath() != null;

	/** Marco de ventana nativo: no implementado; los scripts usan su escalado propio de respaldo. */
	public static function setWindowFrame(scale:Float):Bool
		return false;

	@:functionCode('
		FILE *meminfo = fopen("/proc/meminfo", "r");

		if(meminfo == NULL)
			return -1;

		char line[256];
		while(fgets(line, sizeof(line), meminfo))
		{
			int ram;
			if(sscanf(line, "MemTotal: %d kB", &ram) == 1)
			{
				fclose(meminfo);
				return (ram / 1024);
			}
		}

		fclose(meminfo);
		return -1;
	')
	public static function getTotalRam():Float
	{
		return 0;
	}
}
#end