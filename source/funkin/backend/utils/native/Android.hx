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

	static var __launchFn:Dynamic = null;
	static var __offerFn:Dynamic = null;

	/** Abre otra app por su nombre de paquete. true si se abrio; false si no esta instalada. */
	public static function launchApp(packageName:String):Bool
	{
		try
		{
			if (__launchFn == null)
				__launchFn = JNI.createStaticMethod("com/benjitaskr/lol/AppUtil", "launch", "(Ljava/lang/String;)Z");
			return __launchFn(packageName) == true;
		}
		catch (e:Dynamic) {}
		return false;
	}

	/**
	 * Va directo a la instalacion del APK (sin dialogos): abre el instalador del sistema.
	 * `path` puede ser absoluta o relativa a la carpeta del motor (ej. "mods/bikini-horrors/songs/abuela/ABUELA.apk").
	 * true si el archivo existe y se inicio la instalacion.
	 */
	public static function offerAppInstall(path:String, appName:String):Bool
	{
		try
		{
			if (path != null && !StringTools.startsWith(path, "/"))
				path = mobile.backend.MobileUtil.getDirectory() + path;
			if (__offerFn == null)
				__offerFn = JNI.createStaticMethod("com/benjitaskr/lol/AppUtil", "offer", "(Ljava/lang/String;Ljava/lang/String;)Z");
			return __offerFn(path, appName) == true;
		}
		catch (e:Dynamic) {}
		return false;
	}

	static var __folderFn:Dynamic = null;

	/** Abre una carpeta en la app de archivos del telefono. `path` absoluta, o relativa a la carpeta del motor. */
	public static function openFolder(path:String):Bool
	{
		try
		{
			if (path != null && !StringTools.startsWith(path, "/"))
				path = mobile.backend.MobileUtil.getDirectory() + path;
			if (__folderFn == null)
				__folderFn = JNI.createStaticMethod("com/benjitaskr/lol/FolderUtil", "open", "(Ljava/lang/String;)Z");
			return __folderFn(path) == true;
		}
		catch (e:Dynamic) {}
		return false;
	}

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