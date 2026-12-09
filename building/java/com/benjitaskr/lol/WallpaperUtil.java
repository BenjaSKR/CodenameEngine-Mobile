package com.benjitaskr.lol;

import android.app.Activity;
import android.app.WallpaperManager;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import java.io.File;
import java.io.FileOutputStream;
import org.libsdl.app.SDL;

/**
 * Exporta el fondo de pantalla actual del telefono a un archivo en la carpeta de cache de la app
 * para que el juego lo cargue como una imagen normal. Devuelve "" si no hay acceso.
 */
public class WallpaperUtil
{
	private static final int MAX_SIDE = 1920;
	private static final long MAX_AGE_MS = 60000;

	public static String getPath()
	{
		try
		{
			Activity activity = (Activity) SDL.getContext();
			if (activity == null) return "";

			File out = new File(activity.getCacheDir(), "wallpaper.jpg");
			if (out.exists() && out.length() > 0 && (System.currentTimeMillis() - out.lastModified()) < MAX_AGE_MS)
				return out.getAbsolutePath();

			WallpaperManager wm = WallpaperManager.getInstance(activity);
			Drawable d = wm.getDrawable();
			if (d == null) return "";

			Bitmap src;
			if (d instanceof BitmapDrawable && ((BitmapDrawable) d).getBitmap() != null)
				src = ((BitmapDrawable) d).getBitmap();
			else
			{
				int w = Math.max(1, d.getIntrinsicWidth());
				int h = Math.max(1, d.getIntrinsicHeight());
				src = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
				Canvas c = new Canvas(src);
				d.setBounds(0, 0, w, h);
				d.draw(c);
			}

			Bitmap scaled = src;
			int big = Math.max(src.getWidth(), src.getHeight());
			if (big > MAX_SIDE)
			{
				float k = (float) MAX_SIDE / (float) big;
				scaled = Bitmap.createScaledBitmap(src, Math.max(1, Math.round(src.getWidth() * k)), Math.max(1, Math.round(src.getHeight() * k)), true);
			}

			FileOutputStream fos = new FileOutputStream(out);
			scaled.compress(Bitmap.CompressFormat.JPEG, 90, fos);
			fos.flush();
			fos.close();
			return out.getAbsolutePath();
		}
		catch (Throwable t)
		{
			return "";
		}
	}
}
