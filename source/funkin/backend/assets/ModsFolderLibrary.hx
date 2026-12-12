package funkin.backend.assets;

import openfl.utils.AssetLibrary;
import lime.media.AudioBuffer;
import lime.graphics.Image;
import lime.text.Font;
import lime.utils.Bytes;

#if MOD_SUPPORT
import sys.FileStat;
import sys.FileSystem;
#end

using StringTools;

class ModsFolderLibrary extends AssetLibrary implements IModsAssetLibrary {
	public var basePath:String;
	public var modName:String;
	public var libName:String;
	//public var useImageCache:Bool = true;
	public var prefix = 'assets/';

	public function new(basePath:String, libName:String, ?modName:String) {
		this.basePath = basePath;
		this.libName = libName;
		this.prefix = 'assets/$libName/';
		this.modName = modName == null ? libName : modName;
		super();
	}

	function toString():String {
		return '(ModsFolderLibrary: $modName)';
	}

	#if MOD_SUPPORT
	private var editedTimes:Map<String, Float> = [];
	public var _parsedAsset:String = null;

	public function getEditedTime(asset:String):Null<Float> {
		return editedTimes[asset];
	}

	public override function getAudioBuffer(id:String):AudioBuffer {
		if (!exists(id, "SOUND"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = FileSystem.stat(path).mtime.getTime();
		var e = AudioBuffer.fromFile(path);
		// LimeAssets.cache.audio.set('$libName:$id', e);
		return e;
	}

	public override function getBytes(id:String):Bytes {
		if (!exists(id, "BINARY"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = FileSystem.stat(path).mtime.getTime();
		var e = Bytes.fromFile(path);
		return e;
	}

	public override function getFont(id:String):Font {
		if (!exists(id, "FONT"))
			return null;
		var path = getAssetPath();
		editedTimes[id] = FileSystem.stat(path).mtime.getTime();
		return ModsFolder.registerFont(Font.fromFile(path));
	}

	public override function getImage(id:String):Image {
		if (!exists(id, "IMAGE"))
			return null;
		var path = getAssetPath();
		if (!__fileExistsAt(path)) return null; // solo existe el .astc (lo carga AstcLoader)
		editedTimes[id] = FileSystem.stat(path).mtime.getTime();

		var e = Image.fromFile(path);
		return e;
	}

	public override function getPath(id:String):String {
		if (!__parseAsset(id)) return null;
		return getAssetPath();
	}

	public inline function getFolders(folder:String):Array<String>
		return __getFiles(folder, true);

	public inline function getFiles(folder:String):Array<String>
		return __getFiles(folder, false);

	// Cache de listados de carpeta (readDirectory + un isDirectory por entrada es muy lento en /sdcard y el
	// PlayState escanea las mismas carpetas varias veces al cargar). Una sola pasada guarda archivos y carpetas;
	// caduca a los 3 s y se vacia junto con la cache de exists (cambio de state / recarga de mods).
	static var __dirCache:Map<String, {t:Float, files:Array<String>, folders:Array<String>}> = [];

	public function __getFiles(folder:String, folders:Bool = false) {
		if (!folder.endsWith("/")) folder += "/";
		if (!__parseAsset(folder)) return [];
		var path = getAssetPath();
		var now = Sys.time();
		var c = __dirCache.get(path);
		if (c != null && now - c.t < 3.0)
			return (folders ? c.folders : c.files).copy();
		try {
			var files:Array<String> = [];
			var dirs:Array<String> = [];
			for(e in FileSystem.readDirectory(path))
				if (FileSystem.isDirectory('$path$e')) dirs.push(e);
				else files.push(e);
			__dirCache.set(path, {t: now, files: files, folders: dirs});
			return (folders ? dirs : files).copy();
		} catch(e) {
			// woops!!
		}
		return [];
	}

	// Cache de FileSystem.exists (en /sdcard cada consulta es lenta). Positivos: validos hasta el
	// proximo cambio de state. Negativos: ademas caducan a los 3 s por si un script crea el archivo.
	static var __existsCache:Map<String, Float> = [];

	public static function clearExistsCache():Void {
		__existsCache.clear();
		__dirCache.clear();
	}

	function __fileExistsAt(path:String):Bool {
		var c = __existsCache.get(path);
		if (c != null && (c == 0 || Sys.time() - c < 3.0)) return c == 0;
		var r = FileSystem.exists(path);
		__existsCache.set(path, r ? 0 : Sys.time());
		return r;
	}

	function __fileExists():Bool
		return __fileExistsAt(getAssetPath());

	public override function exists(asset:String, type:String):Bool {
		if(!__parseAsset(asset)) return false;
		if (__fileExists()) return true;
		// "imagen.astc" reemplaza a "imagen.png": si falta el png pero existe el astc, cuenta como existente
		// (AstcLoader, llamado desde Assets.getBitmapData, es quien lo carga).
		if (_parsedAsset.endsWith(".png"))
			return __fileExistsAt(basePath + "/" + _parsedAsset.substr(0, _parsedAsset.length - 4) + ".astc");
		return false;
	}

	private function getAssetPath() {
		return '$basePath/$_parsedAsset';
	}

	private function __isCacheValid(cache:Map<String, Dynamic>, asset:String, isLocalCache:Bool = false) {
		if (!editedTimes.exists(asset))
			return false;
		var editedTime = editedTimes[asset];
		if (editedTime == null || editedTime < FileSystem.stat(getPath(asset)).mtime.getTime()) {
			// destroy already existing to prevent memory leak!!!
			/*var asset = cache[asset];
			if (asset != null) {
				switch(Type.getClass(asset)) {
					case lime.graphics.Image:
						trace("getting rid of image cause replaced");
						cast(asset, lime.graphics.Image);
				}
			}*/
			return false;
		}

		if (!isLocalCache) asset = '$libName:$asset';

		return cache.exists(asset) && cache[asset] != null;
	}

	private function __parseAsset(asset:String):Bool {
		if (!asset.startsWith(prefix)) return false;
		_parsedAsset = asset.substr(prefix.length);
		if(ModsFolder.useLibFile) {
			var file = new haxe.io.Path(_parsedAsset);
			if(file.file.startsWith("LIB_")) {
				var library = file.file.substr(4);
				if(library != modName) return false;

				_parsedAsset = file.dir + "." + file.ext;
			}
		}
		return true;
	}

	public override function list(type:String):Array<String> {
		var result = [];
		__listAppend(result, '');
		return result;
	}

	function __listAppend(arr:Array<String>, folder:String) {
		for(file in FileSystem.readDirectory('$basePath/$folder')) {
			var fullPath = '$basePath/$folder/$file';
			if (FileSystem.isDirectory(fullPath))
				__listAppend(arr, '$folder$file/');
			else
				arr.push('$prefix$folder$file');
		}
	}
	#end

	// Backwards compat

	@:noCompletion public var folderPath(get, set):String;
	@:noCompletion private inline function get_folderPath():String {
		return basePath;
	}
	@:noCompletion private inline function set_folderPath(value:String):String {
		return basePath = value;
	}
}