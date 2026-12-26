package funkin.backend.utils;

#if sys
import haxe.io.Input;
import haxe.zip.Reader;
import sys.io.File;
import sys.io.FileInput;

import haxe.io.Bytes;

/**
 * Class that extends Reader allowing you to load ZIP entries without blowing your RAM up!!
 * ~~Half of the code is taken from haxe libraries btw~~ Reworked by ItsLJcool to actually work for zip files.
 */
class SysZip {
	var fileInput:FileInput;
	var filePath:String;

	public var entries:List<SysZipEntry> = new List();

	/** Bytes que hay antes del zip real (0 en un zip normal; >0 en un autoextraible). */
	public var zipBase:Int = 0;

	/**
	 * Opens a zip from a specified path.
	 * @param path Path to the zip file. (With the extension)
	 */
	public static function openFromFile(path:String) { return new SysZip(path); } // keeping for compatibility.

	/**
	 * Creates a new SysZip from a specified path.
	 * @param path Path to the zip file. (With the extension)
	 */
	public function new(path:String) {
		this.filePath = path;
		fileInput = File.read(path, true);

		updateEntries(); // automatic but if you feel like you don't want it to be automatic, you can remove this.
	}

	/**
	 * Unzips and returns all of the data present in an entry.
	 * @param f Entry to read from.
	 */
	public function unzipEntry(f:SysZipEntry):Bytes {
		if (f.fileSize <= 0) return Bytes.alloc(0);
		
		fileInput.seek(f.seekPos, SeekBegin);
		var data = fileInput.read(f.compressedSize);
		
		if (!f.compressed) return data;

		var c = new haxe.zip.Uncompress(-15);
		var s = Bytes.alloc(f.fileSize);
		var r = c.execute(data, 0, s, 0);
		c.close();

		if (!r.done || r.read != data.length || r.write != f.fileSize) throw 'Invalid compressed data for ${f.fileName} | ${f.compressedSize} -> ${f.fileSize}';
		return s;
	}

	/**
	 * Updates the `entries` list with the current contents of the zip file.
	 * This is done when the zip is read from SysZip the first time, but if you REALLY need to re-update the entries, you can call this again.
	 * 
	 * Note: Calling this function will hold up the game as it has to read the ENTIRE zip, so if it's large like 1GiB or more, it might take a second or more.
	 */
	public function updateEntries() {
		if (entries.length > 0) {
			entries.clear();
			entries = new List();
		}
		
		// --- locate End of Central Directory (EOCD) ---
		var fileSize:Int = sys.FileSystem.stat(this.filePath).size;
		var scanSize:Int = (65535 + 22 < fileSize) ? 65535 + 22 : fileSize;

		fileInput.seek(fileSize - scanSize, SeekBegin);

		var buf = fileInput.read(scanSize);
		var b = new haxe.io.BytesInput(buf);

		// busca la firma 0x06054b50 desde el final (el zip puede tener comentario al final)
		var eocd:Int = -1;
		var i:Int = buf.length - 22;
		while (i >= 0) {
			if (buf.get(i) == 0x50 && buf.get(i + 1) == 0x4b && buf.get(i + 2) == 0x05 && buf.get(i + 3) == 0x06) { eocd = i; break; }
			i--;
		}
		if (eocd < 0) throw 'No es un zip valido (no se encontro el final del directorio): $filePath';

		b.position = eocd + 12;
		var cdSize:Int = b.readInt32();
		var cdOffset:Int = b.readInt32();

		// Si el zip tiene algo pegado delante (autoextraible .exe renombrado a .zip), todos los offsets
		// estan corridos por el tamano de ese programa.
		var eocdAbs:Int = (fileSize - scanSize) + eocd;
		zipBase = eocdAbs - cdSize - cdOffset;
		if (zipBase < 0) zipBase = 0;

		// --- read central directory ---
		fileInput.seek(cdOffset + zipBase, SeekBegin);
		while (true) {
			if (fileInput.readInt32() != 0x02014b50) break; // central dir file header signature

			fileInput.seek(6, SeekCur); // version/flags
			var compression_method = fileInput.readUInt16();
			fileInput.seek(8, SeekCur); // time/date + CRC32 (4, 4)
			var compressed_size = fileInput.readInt32();
			var uncompressed_size = fileInput.readInt32();
			var nameLen = fileInput.readUInt16();
			var extraLen = fileInput.readUInt16();
			var commentLen = fileInput.readUInt16();
			fileInput.seek(8, SeekCur); // skip disk number/start attrs
			var localHeaderOffset = fileInput.readInt32() + zipBase;

			var name = fileInput.read(nameLen).toString();

			// skip central directory extra/comment
			fileInput.seek(extraLen + commentLen, SeekCur);

			// --- compute correct seekPos using local header ---
			var curPos = fileInput.tell();
			// I also forgor what the `+ 26` is for, so uh my b chat
			fileInput.seek(localHeaderOffset + 26, SeekBegin);
			var localNameLen = fileInput.readUInt16();
			var localExtraLen = fileInput.readUInt16();
			fileInput.seek(curPos, SeekBegin);

			// I completely forgot that we don't really need to log the FOLDER of the content because we only care about where the contents are.
			// the folders are labled as 0 bytes anyways so this will save on storing non-required data.
			if (name.endsWith("/")) continue;

			var zipEntry:SysZipEntry = {
				fileName: name,
				fileSize: uncompressed_size,
				// I don't remember what the `+ 30` is for, but probably to offset something
				seekPos: (localHeaderOffset + 30 + localNameLen + localExtraLen),
				compressedSize: compressed_size,
				compressed: (compression_method == 8),
			};
			entries.add(zipEntry);
		}
	}

	/**
	 * calling `dispose` doesn't actually kill the class, you can still access the entries.
	 * disposing of SysZip will free the compressed file from being used by the engine.
	 */
	public function dispose() {
		if (fileInput != null) fileInput.close();
	}
}

typedef SysZipEntry = {
	var fileName:String;
	var fileSize:Int;
	var seekPos:Int;
	var compressedSize:Int;
	var compressed:Bool;
}
#end