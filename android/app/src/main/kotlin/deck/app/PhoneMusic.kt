package deck.app

import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.provider.MediaStore.Audio.Media
import deck.core.Song
import deck.core.songsByTitle

/** The songs that are on this phone, as Android lists them. */
object PhoneMusic {
    fun read(context: Context): List<Song> {
        val columns = arrayOf(Media._ID, Media.TITLE, Media.ARTIST, Media.ALBUM, Media.DURATION, Media.ALBUM_ID)
        val songs = mutableListOf<Song>()
        context.contentResolver.query(Media.EXTERNAL_CONTENT_URI, columns, "${Media.IS_MUSIC} != 0", null, null)?.use { row ->
            while (row.moveToNext()) {
                // Android writes this for a missing name.
                fun name(column: Int) = row.getString(column)?.takeIf { it != "<unknown>" }
                val cover = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), row.getLong(5))
                songs += Song("phone:${row.getLong(0)}", row.getString(1) ?: "Unknown title", name(2), name(3),
                    row.getLong(4) / 1000.0, imageUrl = cover.toString())
            }
        }
        return songsByTitle(songs)
    }

    fun uri(song: Song): Uri = ContentUris.withAppendedId(Media.EXTERNAL_CONTENT_URI, song.id.removePrefix("phone:").toLong())
}
