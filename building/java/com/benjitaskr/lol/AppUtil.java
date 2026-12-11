package com.benjitaskr.lol;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.DialogInterface;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.MediaStore;
import android.provider.Settings;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.OutputStream;
import org.libsdl.app.SDL;

/**
 * Abrir otras apps y ofrecer instalar un APK desde scripts de mods.
 * Se llama desde Haxe via JNI (funkin.backend.utils.native.Android.launchApp / offerAppInstall).
 */
public class AppUtil
{
	private static final String MIME_APK = "application/vnd.android.package-archive";

	// Clases de actividad de lanzamiento conocidas, por si el sistema no deja resolver el paquete (visibilidad de paquetes, Android 11+).
	private static final String[] LAUNCH_CLASSES = new String[] {
		"com.godot.game.GodotAppLauncher",   // ports de Godot (ABUELA)
		"com.godot.game.GodotApp",
		".MainActivity"                      // apps de lime/Haxe (este motor)
	};

	private static Activity activity()
	{
		return (Activity) SDL.getContext();
	}

	/** true si se logro lanzar la app. false si no esta instalada (o no se pudo abrir). */
	public static boolean launch(String pkg)
	{
		Activity a = activity();
		if (a == null || pkg == null || pkg.length() == 0) return false;

		try
		{
			Intent i = a.getPackageManager().getLaunchIntentForPackage(pkg);
			if (i != null)
			{
				i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
				a.startActivity(i);
				return true;
			}
		}
		catch (Throwable t) {}

		// Sin <queries> el paquete puede no ser visible: se prueba el componente explicito (no depende de la visibilidad).
		for (String cls : LAUNCH_CLASSES)
		{
			try
			{
				Intent i = new Intent(Intent.ACTION_MAIN);
				i.addCategory(Intent.CATEGORY_LAUNCHER);
				i.setClassName(pkg, cls.startsWith(".") ? pkg + cls : cls);
				i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
				a.startActivity(i);
				return true;
			}
			catch (ActivityNotFoundException e) {}
			catch (Throwable t) {}
		}
		return false;
	}

	/** Muestra "no esta instalada, ¿instalar?" y, si el usuario acepta, abre el instalador del sistema con el APK. */
	public static boolean offer(final String apkPath, final String appName)
	{
		final Activity a = activity();
		if (a == null) return false;
		final boolean exists = apkPath != null && new File(apkPath).isFile();

		a.runOnUiThread(new Runnable()
		{
			public void run()
			{
				try
				{
					AlertDialog.Builder b = new AlertDialog.Builder(a);
					b.setTitle(appName + " no esta instalada");
					if (exists)
					{
						b.setMessage("Para continuar hace falta instalar " + appName + ". ¿Instalarla ahora?");
						b.setPositiveButton("Instalar", new DialogInterface.OnClickListener()
						{
							public void onClick(DialogInterface d, int w) { install(apkPath, appName); }
						});
						b.setNegativeButton("Cancelar", null);
					}
					else
					{
						b.setMessage("No se encontro el archivo:\n" + apkPath);
						b.setPositiveButton("OK", null);
					}
					b.show();
				}
				catch (Throwable t) {}
			}
		});
		return exists;
	}

	/** Abre el instalador de paquetes con el APK. Si falta el permiso "instalar apps desconocidas", abre esa pantalla de ajustes. */
	public static boolean install(String apkPath, String appName)
	{
		Activity a = activity();
		if (a == null) return false;
		try
		{
			File f = new File(apkPath);
			if (!f.isFile()) return false;

			if (Build.VERSION.SDK_INT >= 26 && !a.getPackageManager().canRequestPackageInstalls())
			{
				Intent s = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + a.getPackageName()));
				s.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
				a.startActivity(s);
				return false; // el usuario da el permiso y vuelve a intentarlo
			}

			Uri uri;
			if (Build.VERSION.SDK_INT >= 29)
				uri = copyToDownloads(a, f, appName);
			else
				uri = legacyUri(f);
			if (uri == null) return false;

			Intent i = new Intent(Intent.ACTION_VIEW);
			i.setDataAndType(uri, MIME_APK);
			i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
			a.startActivity(i);
			return true;
		}
		catch (Throwable t) {}
		return false;
	}

	// Android 10+: se copia a Descargas con MediaStore; da un content:// que el instalador puede leer sin FileProvider propio.
	private static Uri copyToDownloads(Activity a, File f, String appName) throws Exception
	{
		ContentResolver r = a.getContentResolver();
		String display = f.getName();
		try { r.delete(MediaStore.Downloads.EXTERNAL_CONTENT_URI, MediaStore.MediaColumns.DISPLAY_NAME + "=?", new String[] { display }); }
		catch (Throwable t) {}

		ContentValues v = new ContentValues();
		v.put(MediaStore.MediaColumns.DISPLAY_NAME, display);
		v.put(MediaStore.MediaColumns.MIME_TYPE, MIME_APK);
		v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS);
		Uri uri = r.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
		if (uri == null) return null;

		InputStream in = new FileInputStream(f);
		OutputStream out = r.openOutputStream(uri);
		try
		{
			byte[] buf = new byte[1 << 16];
			int n;
			while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
		}
		finally { in.close(); out.close(); }
		return uri;
	}

	// Android 5-9: file:// (en 7-9 hay que quitar la comprobacion de FileUriExposed).
	private static Uri legacyUri(File f)
	{
		try
		{
			if (Build.VERSION.SDK_INT >= 24)
				android.os.StrictMode.class.getMethod("disableDeathOnFileUriExposure").invoke(null);
		}
		catch (Throwable t) {}
		return Uri.fromFile(f);
	}
}
