package com.benjitaskr.lol;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.net.Uri;
import android.os.Environment;
import android.widget.Toast;
import java.io.File;
import org.libsdl.app.SDL;

/**
 * Abre una carpeta del almacenamiento externo en la app de archivos del telefono.
 * Se llama desde Haxe via JNI (funkin.backend.utils.native.Android.openFolder).
 */
public class FolderUtil
{
	private static final String AUTHORITY = "com.android.externalstorage.documents";

	private static void toast(final Activity a, final String msg)
	{
		a.runOnUiThread(new Runnable() { public void run() { Toast.makeText(a, msg, Toast.LENGTH_LONG).show(); } });
	}

	private static boolean tryStart(Activity a, Intent i)
	{
		try
		{
			i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
			a.startActivity(i);
			return true;
		}
		catch (ActivityNotFoundException e) {}
		catch (Exception e) {}
		return false;
	}

	/** true si se logro abrir la app de archivos. Si no, muestra la ruta en un aviso. */
	public static boolean open(String path)
	{
		Activity a = (Activity) SDL.getContext();
		if (a == null || path == null || path.length() == 0) return false;

		try
		{
			File dir = new File(path);
			if (!dir.exists()) dir.mkdirs();

			String root = Environment.getExternalStorageDirectory().getAbsolutePath();
			String abs = dir.getAbsolutePath();
			String rel = abs.startsWith(root) ? abs.substring(root.length()) : null;
			if (rel != null && rel.startsWith("/")) rel = rel.substring(1);

			if (rel != null)
			{
				String docId = "primary:" + rel;

				// 1) abrir la carpeta directamente en el selector de documentos del sistema
				Uri doc = Uri.parse("content://" + AUTHORITY + "/document/" + Uri.encode(docId));
				Intent i1 = new Intent(Intent.ACTION_VIEW);
				i1.setDataAndType(doc, "vnd.android.document/directory");
				if (tryStart(a, i1)) return true;

				// 2) como "tree" (algunos telefonos solo entienden este formato)
				Uri tree = Uri.parse("content://" + AUTHORITY + "/tree/" + Uri.encode(docId));
				Intent i2 = new Intent(Intent.ACTION_VIEW);
				i2.setDataAndType(tree, "vnd.android.document/directory");
				if (tryStart(a, i2)) return true;

				// 3) abrir la raiz del almacenamiento
				Uri rootUri = Uri.parse("content://" + AUTHORITY + "/root/primary");
				Intent i3 = new Intent(Intent.ACTION_VIEW);
				i3.setDataAndType(rootUri, "vnd.android.document/root");
				if (tryStart(a, i3)) { toast(a, path); return true; }
			}

			// 4) ultima opcion: la app de archivos por defecto
			Intent i4 = new Intent("android.intent.action.VIEW_DOWNLOADS");
			if (tryStart(a, i4)) { toast(a, path); return true; }

			toast(a, path);
		}
		catch (Exception e) {}
		return false;
	}
}
