package com.baiazeth.mac_takip

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.Socket
import java.util.Collections
import java.util.concurrent.Callable
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class MainActivity : FlutterActivity() {

    private val channelName = "com.baiazeth.mac_takip/native"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val worker = Executors.newFixedThreadPool(4)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getWifiInfo" -> {
                    worker.execute {
                        val info = collectWifiInfo()
                        mainHandler.post { result.success(info) }
                    }
                }
                "scanChunk" -> {
                    val base = call.argument<String>("networkBase") ?: "192.168.1."
                    val start = call.argument<Int>("start") ?: 1
                    val count = call.argument<Int>("count") ?: 64
                    worker.execute {
                        val devices = scanChunk(base, start, count)
                        mainHandler.post { result.success(devices) }
                    }
                }
                "getArpTable" -> {
                    worker.execute {
                        val table = readArpTable()
                        mainHandler.post { result.success(table) }
                    }
                }
                "getStorage" -> {
                    val key = call.argument<String>("key") ?: ""
                    val prefs = getSharedPreferences("mac_takip", Context.MODE_PRIVATE)
                    result.success(prefs.getString(key, null))
                }
                "setStorage" -> {
                    val key = call.argument<String>("key") ?: ""
                    val value = call.argument<String>("value") ?: ""
                    val prefs = getSharedPreferences("mac_takip", Context.MODE_PRIVATE)
                    prefs.edit().putString(key, value).apply()
                    result.success(null)
                }
                "requestNotificationPermission" -> {
                    result.success(requestNotificationPermission())
                }
                "notify" -> {
                    val title = call.argument<String>("title") ?: "MAC Takip"
                    val body = call.argument<String>("body") ?: ""
                    val ok = postNotification(title, body)
                    result.success(ok)
                }
                "openWifiSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_WIFI_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    // ------------------------------------------------------------------
    // Wi-Fi bilgileri
    // ------------------------------------------------------------------

    private fun collectWifiInfo(): Map<String, Any> {
        var ssid = ""
        var ip = ""
        var gateway = ""
        var netmask = ""
        var prefixLength = 24
        var dns = ""

        try {
            val wifiManager =
                applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            @Suppress("DEPRECATION")
            val connInfo = wifiManager.connectionInfo
            if (connInfo != null) {
                val rawSsid = connInfo.ssid ?: ""
                val cleaned = rawSsid.trim().trim('"')
                if (cleaned.isNotEmpty() && cleaned != "<unknown ssid>") {
                    ssid = cleaned
                }
                if (connInfo.ipAddress != 0) {
                    ip = intToIp(connInfo.ipAddress)
                }
            }
            @Suppress("DEPRECATION")
            val dhcp = wifiManager.dhcpInfo
            if (dhcp != null) {
                if (ip.isEmpty() && dhcp.ipAddress != 0) ip = intToIp(dhcp.ipAddress)
                if (dhcp.gateway != 0) gateway = intToIp(dhcp.gateway)
                if (dhcp.netmask != 0) netmask = intToIp(dhcp.netmask)
                if (dhcp.dns1 != 0) dns = intToIp(dhcp.dns1)
            }
        } catch (e: Exception) {
            // yoksay
        }

        // ConnectivityManager üzerinden daha güncel bilgiler (IP, ağ geçidi, DNS)
        try {
            val cm =
                applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val network = cm.activeNetwork
            val caps = if (network != null) cm.getNetworkCapabilities(network) else null
            val isWifi = caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
            val props = if (network != null) cm.getLinkProperties(network) else null
            if (props != null) {
                for (addr in props.linkAddresses) {
                    val address = addr.address
                    if (address is Inet4Address && !address.isLoopbackAddress) {
                        ip = address.hostAddress ?: ip
                        prefixLength = addr.getNetworkPrefixLength()
                        netmask = prefixToNetmask(addr.getNetworkPrefixLength())
                    }
                }
                for (route in props.routes) {
                    val hop = route.getNextHop()
                    if (route.isDefaultRoute && hop is Inet4Address) {
                        gateway = hop.hostAddress ?: gateway
                    }
                }
                if (props.dnsServers.isNotEmpty()) {
                    val firstDns = props.dnsServers[0]
                    if (firstDns is Inet4Address) {
                        dns = firstDns.hostAddress ?: dns
                    }
                }
                if (!isWifi) {
                    // Wi-Fi dışındayken SSID boş kalır; IP bilgisi yine de döner.
                }
            }
        } catch (e: Exception) {
            // yoksay
        }

        val mac = collectOwnMac()
        return mapOf<String, Any>(
            "ssid" to ssid,
            "ip" to ip,
            "gateway" to gateway,
            "netmask" to netmask,
            "prefixLength" to prefixLength,
            "dns" to dns,
            "mac" to mac
        )
    }

    private fun collectOwnMac(): String {
        // 1) wlan0 arabiriminin donanım adresi
        try {
            val fromInterface = macFromInterface("wlan0")
            if (fromInterface.isNotEmpty()) return fromInterface
        } catch (e: Exception) {
        }
        // 2) /sys/class/net/wlan0/address
        try {
            val f = File("/sys/class/net/wlan0/address")
            if (f.exists()) {
                val text = f.readText().trim()
                if (text.isNotEmpty() && text != "02:00:00:00:00:00") return text.uppercase()
                if (text.isNotEmpty()) return text.uppercase()
            }
        } catch (e: Exception) {
        }
        // 3) WifiManager (Android 6+ üzerinde genellikle 02:00:00:00:00:00 döner)
        try {
            val wifiManager =
                applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            @Suppress("DEPRECATION")
            val mac = wifiManager.connectionInfo?.macAddress ?: ""
            if (mac.isNotEmpty()) return mac.uppercase()
        } catch (e: Exception) {
        }
        // 4) wlan ile başlayan herhangi bir arabirim
        try {
            val interfaces = NetworkInterface.getNetworkInterfaces()
            while (interfaces.hasMoreElements()) {
                val ni = interfaces.nextElement()
                if (ni.name.startsWith("wlan")) {
                    val hw = ni.hardwareAddress
                    if (hw != null && hw.isNotEmpty()) {
                        return formatMacBytes(hw)
                    }
                }
            }
        } catch (e: Exception) {
        }
        return ""
    }

    private fun macFromInterface(name: String): String {
        val ni = NetworkInterface.getByName(name) ?: return ""
        val hw = ni.hardwareAddress ?: return ""
        if (hw.isEmpty()) return ""
        return formatMacBytes(hw)
    }

    private fun formatMacBytes(bytes: ByteArray): String {
        val sb = StringBuilder()
        for (i in bytes.indices) {
            if (i > 0) sb.append(":")
            sb.append(String.format("%02X", bytes[i]))
        }
        return sb.toString()
    }

    private fun intToIp(value: Int): String {
        return String.format(
            "%d.%d.%d.%d",
            value and 0xFF,
            (value shr 8) and 0xFF,
            (value shr 16) and 0xFF,
            (value shr 24) and 0xFF
        )
    }

    private fun prefixToNetmask(prefix: Int): String {
        if (prefix <= 0) return ""
        if (prefix >= 32) return "255.255.255.255"
        val mask = (0xFFFFFFFFL shl (32 - prefix)) and 0xFFFFFFFFL
        return String.format(
            "%d.%d.%d.%d",
            (mask shr 24) and 0xFF,
            (mask shr 16) and 0xFF,
            (mask shr 8) and 0xFF,
            mask and 0xFF
        )
    }

    // ------------------------------------------------------------------
    // Ağ taraması
    // ------------------------------------------------------------------

    private fun scanChunk(base: String, start: Int, count: Int): List<Map<String, Any>> {
        val reachable = Collections.synchronizedSet(mutableSetOf<String>())
        val latch = CountDownLatch(count)
        val pool = Executors.newFixedThreadPool(32)
        val probePorts = intArrayOf(80, 443, 445, 22, 53, 8080, 135, 139)

        for (i in 0 until count) {
            val ip = base + (start + i).toString()
            pool.execute {
                try {
                    var found = false
                    try {
                        val addr = InetAddress.getByName(ip)
                        if (addr.isReachable(300)) {
                            found = true
                        }
                    } catch (e: Exception) {
                    }
                    if (!found) {
                        for (port in probePorts) {
                            try {
                                val socket = Socket()
                                socket.connect(InetSocketAddress(ip, port), 180)
                                socket.close()
                                found = true
                                break
                            } catch (e: Exception) {
                                // port kapalı / zaman aşımı
                            }
                        }
                    }
                    if (found) reachable.add(ip)
                } finally {
                    latch.countDown()
                }
            }
        }
        try {
            latch.await(30, TimeUnit.SECONDS)
        } catch (e: InterruptedException) {
        }
        pool.shutdown()

        // Tarama sonrası ARP tablosunu oku: IP -> MAC eşlemesi
        val arpByIp = mutableMapOf<String, String>()
        for (entry in readArpTable()) {
            val entryIp = entry["ip"] as? String ?: ""
            val entryMac = entry["mac"] as? String ?: ""
            if (entryIp.isNotEmpty() && entryMac.isNotEmpty()) {
                arpByIp[entryIp] = entryMac
            }
        }
        // ARP tablosunda olup erişilebilir kümede olmayanları da ekle
        val allIps = Collections.synchronizedSet(mutableSetOf<String>())
        allIps.addAll(reachable)
        allIps.addAll(arpByIp.keys)

        val results = mutableListOf<Map<String, Any>>()
        val hostnamePool = Executors.newFixedThreadPool(8)
        for (ip in allIps) {
            val mac = arpByIp[ip] ?: ""
            var hostname = ""
            try {
                val future = hostnamePool.submit(Callable {
                    try {
                        val name = InetAddress.getByName(ip).hostName
                        if (name != null && name != ip) name else ""
                    } catch (e: Exception) {
                        ""
                    }
                })
                hostname = future.get(700, TimeUnit.MILLISECONDS) ?: ""
            } catch (e: Exception) {
                hostname = ""
            }
            results.add(
                mapOf<String, Any>(
                    "ip" to ip,
                    "mac" to mac,
                    "hostname" to hostname
                )
            )
        }
        hostnamePool.shutdown()
        results.sortBy { it["ip"] as String }
        return results
    }

    private fun readArpTable(): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        try {
            val file = File("/proc/net/arp")
            if (file.exists()) {
                val lines = file.readLines()
                for (index in lines.indices) {
                    if (index == 0) continue // başlık satırı
                    val parts = lines[index].trim().split(Regex("\\s+"))
                    if (parts.size >= 4) {
                        val ip = parts[0]
                        val mac = parts[3].uppercase()
                        if (mac.isNotEmpty() && mac != "00:00:00:00:00:00") {
                            list.add(mapOf<String, Any>("ip" to ip, "mac" to mac, "hostname" to ""))
                        }
                    }
                }
            }
        } catch (e: Exception) {
            // Android sürümüne göre /proc/net/arp okunamayabilir
        }
        return list
    }

    // ------------------------------------------------------------------
    // Bildirimler
    // ------------------------------------------------------------------

    private fun requestNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT >= 33) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) {
                try {
                    requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        1001
                    )
                } catch (e: Exception) {
                }
            }
            return granted
        }
        return true
    }

    private fun postNotification(title: String, body: String): Boolean {
        try {
            if (Build.VERSION.SDK_INT >= 33) {
                val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                if (!granted) return false
            }
            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channelId = "mac_takip_alerts"
            if (Build.VERSION.SDK_INT >= 26) {
                val channel = NotificationChannel(
                    channelId,
                    "MAC Takip Uyarıları",
                    NotificationManager.IMPORTANCE_HIGH
                )
                channel.description = "Bilinmeyen cihaz tespit edildiğinde uyarır"
                manager.createNotificationChannel(channel)
            }
            val builder: Notification.Builder =
                if (Build.VERSION.SDK_INT >= 26) {
                    Notification.Builder(this, channelId)
                } else {
                    @Suppress("DEPRECATION")
                    Notification.Builder(this)
                }
            val notification = builder
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .build()
            val id = (System.currentTimeMillis() % 100000).toInt()
            manager.notify(id, notification)
            return true
        } catch (e: Exception) {
            return false
        }
    }
}
