package deck.app

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.telephony.TelephonyManager
import android.text.format.DateFormat
import java.util.Date

/** What Android's own bar says, for Classic, which shows it on the player instead. `signal` is from 0 to 4, and null without a connection. */
data class PhoneStatus(val time: String = "", val battery: Float = 1f, val isCharging: Boolean = false, val signal: Int? = null) {
    companion object {
        fun read(context: Context): PhoneStatus {
            val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
            val whole = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
            return PhoneStatus(
                DateFormat.getTimeFormat(context).format(Date()),
                if (level < 0) 1f else level / whole.toFloat(),
                (battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0) != 0,
                // Some makers guard this more than Android does. Full bars are better than no app.
                runCatching { signal(context) }.getOrDefault(4),
            )
        }

        private fun signal(context: Context): Int? {
            val connections = context.getSystemService(ConnectivityManager::class.java)
            val present = connections.getNetworkCapabilities(connections.activeNetwork) ?: return null
            val strength = present.signalStrength
            if (present.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) && strength != NetworkCapabilities.SIGNAL_STRENGTH_UNSPECIFIED) {
                val wifi = context.getSystemService(WifiManager::class.java)
                return wifi.calculateSignalLevel(strength) * 4 / maxOf(1, wifi.maxSignalLevel)
            }
            if (present.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
                return context.getSystemService(TelephonyManager::class.java)?.signalStrength?.level ?: 4
            }
            // Connected some other way, such as by cable.
            return 4
        }
    }
}
