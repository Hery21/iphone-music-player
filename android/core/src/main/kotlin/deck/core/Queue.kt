package deck.core

enum class Repeat { Off, All, One }

/**
 * The songs that play one after the other, in their own or in random order. It holds objects of any kind, and the same one
 * may be in it more than once.
 *
 * `items` only grows. `natural` and `order` hold places in it, so that an item that is there twice stays two.
 */
class Queue<T : Any>(items: List<T>, startAt: Int = 0, shuffled: Boolean = false) {
    private val items = items.toMutableList()
    private var natural = items.indices.toMutableList()
    private var order = natural.toMutableList()
    private var position = if (startAt in items.indices) startAt else 0

    var repeat = Repeat.Off

    /** Turning it off puts the items back in their own order. The current item stays in both cases. */
    var shuffled = false
        set(value) {
            if (value == field) return
            field = value
            val current = order.getOrNull(position)
            val next = natural.toMutableList()
            if (value) {
                if (current != null) next.remove(current)
                next.shuffle()
                if (current != null) next.add(0, current)
            }
            if (current != null) position = next.indexOf(current)
            order = next
        }

    init {
        this.shuffled = shuffled
    }

    /** Null only if the queue is empty or has ended. */
    val current: T? get() = order.getOrNull(position)?.let { items[it] }

    /** What comes after the current item, without repeating. */
    val upcoming: List<T> get() = order.drop(position + 1).map { items[it] }

    /** Goes on after an item has played to its end. */
    fun advance(): T? = if (repeat == Repeat.One && current != null) current else skipToNext()

    /** The user's "next". It leaves an item that is set to repeat. */
    fun skipToNext(): T? {
        if (position < order.size) position++
        if (position < order.size || repeat != Repeat.All || order.isEmpty()) return current
        if (shuffled) {
            // A new round has a new order, but never the same song twice in a row.
            val last = order.last()
            order.shuffle()
            if (order.size > 1 && order.first() == last) order.add(order.removeAt(0))
        }
        position = 0
        return current
    }

    /** The user's "previous". Stays at the first item, unless the whole queue repeats. */
    fun skipToPrevious(): T? {
        if (position > 0) position-- else if (repeat == Repeat.All && order.isNotEmpty()) position = order.size - 1
        return current
    }

    fun skipToUpcoming(index: Int): T? {
        if (index in 0 until upcomingCount) position += index + 1
        return current
    }

    fun playNext(item: T) {
        items.add(item)
        val added = items.size - 1
        val present = order.getOrNull(position)
        natural.add(if (present == null) natural.size else natural.indexOf(present) + 1, added)
        order.add(if (present == null) order.size else position + 1, added)
    }

    fun addToEnd(item: T) {
        items.add(item)
        natural.add(items.size - 1)
        order.add(items.size - 1)
    }

    fun removeUpcoming(index: Int) {
        if (index !in 0 until upcomingCount) return
        natural.remove(order.removeAt(position + 1 + index))
    }

    /** Both places are in [upcoming]. */
    fun moveUpcoming(from: Int, to: Int) {
        if (from !in 0 until upcomingCount || to !in 0 until upcomingCount) return
        order.add(position + 1 + to, order.removeAt(position + 1 + from))
        // Moved by hand, that is the queue's own order from now on, unless it is a random one.
        if (!shuffled) natural = order.toMutableList()
    }

    private val upcomingCount get() = maxOf(0, order.size - position - 1)
}
