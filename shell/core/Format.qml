pragma Singleton

import Quickshell

// Shared formatting, so every page says sizes the same way.
Singleton {
    // 1536 -> "2 MB" ... "1.5 GB": whole numbers from 10 GB, one decimal from 1.
    function bytes(b) {
        const g = b / 1073741824
        return g >= 10 ? Math.round(g) + " GB" : (g >= 1 ? g.toFixed(1) + " GB" : Math.max(1, Math.round(b / 1048576)) + " MB")
    }
}
