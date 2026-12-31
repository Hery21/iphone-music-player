package deck.app

import android.content.Context
import android.content.Intent
import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** How each song played, for finding faults. It holds titles, but no addresses. */
object Report {
    private const val MaxSize = 200_000L
    private var file: File? = null

    fun open(context: Context) {
        if (file != null) return
        file = File(context.filesDir, "report.txt")
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName
        log("--- version $version on Android ${android.os.Build.VERSION.RELEASE}, ${android.os.Build.MODEL} ---")
    }

    @Synchronized
    fun log(line: String) {
        Log.i("Deck", line)
        val file = file ?: return
        // The older half goes when it has become long.
        if (file.length() > MaxSize) file.writeText(file.readText().takeLast(MaxSize.toInt() / 2).substringAfter('\n'))
        file.appendText("${SimpleDateFormat("MM-dd HH:mm:ss", Locale.ROOT).format(Date())}  $line\n")
    }

    fun share(context: Context) {
        // Android passes on only so much text at once.
        val text = file?.takeIf { it.exists() }?.readText()?.takeLast(60_000) ?: return
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text).putExtra(Intent.EXTRA_SUBJECT, "Deck report")
        context.startActivity(Intent.createChooser(send, "Send the report"))
    }
}
