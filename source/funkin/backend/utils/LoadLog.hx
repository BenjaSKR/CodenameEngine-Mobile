package funkin.backend.utils;

#if sys
import sys.io.File;
import sys.FileSystem;
#end

/**
 * Mide cuanto tarda cada fase de la carga de una cancion y lo agrega a `loadlog.txt`
 * (Android: carpeta del motor, ej. /sdcard/.CodenameEngine1.0.1/loadlog.txt; PC: junto al ejecutable).
 */
final class LoadLog {
	static var name:String = "?";
	static var t0:Float = 0;
	static var last:Float = 0;
	static var parts:Array<String> = [];
	static var active:Bool = false;

	public static function begin(song:String) {
		name = song;
		t0 = last = haxe.Timer.stamp();
		parts = [];
		active = true;
	}

	public static function mark(label:String) {
		if (!active) return;
		var n = haxe.Timer.stamp();
		parts.push('$label=${Std.int((n - last) * 1000)}ms');
		last = n;
	}

	public static function finish() {
		if (!active) return;
		mark("fin");
		active = false;
		#if sys
		try {
			var total = Std.int((haxe.Timer.stamp() - t0) * 1000);
			var mem = Std.int(MemoryUtil.currentMemUsage() / 1024 / 1024);
			var d = Date.now();
			var line = '[${DateTools.format(d, "%Y-%m-%d %H:%M:%S")}] $name | TOTAL ${total}ms | RAM ${mem}MB | ' + parts.join(" | ") + "\n";
			trace('[LOAD] ' + line);
			var dir = #if android mobile.backend.MobileUtil.getDirectory() #else Sys.getCwd() #end;
			var path = dir + "loadlog.txt";
			var out = File.append(path, false);
			out.writeString(line);
			out.close();
		} catch (e:Dynamic) {}
		#end
	}
}
