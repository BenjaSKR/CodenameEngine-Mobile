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

			File out = new File(activity.getCacheDir(), "wallpaper_16x9.jpg");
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

			// Recorte centrado a 16:9: el script del juego estira la imagen a 16:9 y un fondo vertical se veria aplastado.
			Bitmap scaled = src;
			int sw = src.getWidth(), sh = src.getHeight();
			int cw = sw, ch = Math.round(sw * 9f / 16f);
			if (ch > sh) { ch = sh; cw = Math.round(sh * 16f / 9f); }
			if (cw != sw || ch != sh)
				scaled = Bitmap.createBitmap(src, (sw - cw) / 2, (sh - ch) / 2, cw, ch);
			src = scaled;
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
