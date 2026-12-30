package deck.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class QueueTest {
    private fun queue(start: Int, shuffled: Boolean = false) = Queue(listOf("a", "b", "c", "d"), start, shuffled)
    private fun upcoming(queue: Queue<String>) = queue.upcoming.joinToString("")

    @Test fun `plays in order and ends`() {
        val queue = queue(1)
        assertEquals("b", queue.current)
        assertEquals("cd", upcoming(queue))
        assertEquals(listOf("c", "d", null, null), List(4) { queue.advance() })
        assertEquals("", upcoming(queue))
        assertEquals("d", queue.skipToPrevious())
    }

    @Test fun repeats() {
        val one = queue(3).apply { repeat = Repeat.One }
        assertEquals("d", one.advance())
        assertNull(one.skipToNext())
        val all = queue(3).apply { repeat = Repeat.All }
        assertEquals("a", all.advance())
        assertEquals("d", all.skipToPrevious())
        assertEquals("a", queue(0).skipToPrevious())
    }

    @Test fun `shuffles the others behind the current song`() {
        val all = listOf("a", "b", "c", "d")
        val orders = mutableSetOf<String>()
        repeat(50) {
            val queue = queue(2, shuffled = true)
            assertEquals("c", queue.current)
            assertEquals(listOf("a", "b", "d"), queue.upcoming.sorted())
            orders += upcoming(queue)
            val current = queue.skipToNext()
            queue.shuffled = false
            assertEquals(current, queue.current)
            assertEquals(all.drop(all.indexOf(current) + 1), queue.upcoming)
        }
        assertTrue(orders.size > 1)
    }

    @Test fun `a new shuffled round does not begin with the last song`() {
        val queue = queue(0, shuffled = true).apply { repeat = Repeat.All }
        var last = queue.current
        repeat(200) {
            val next = queue.advance()
            assertTrue(next != null)
            assertNotEquals(last, next)
            last = next
        }
    }

    @Test fun `can be changed`() {
        val queue = queue(0)
        queue.playNext("x")
        queue.addToEnd("y")
        assertEquals("xbcdy", upcoming(queue))
        queue.moveUpcoming(0, 2)
        assertEquals("bcxdy", upcoming(queue))
        queue.removeUpcoming(1)
        queue.removeUpcoming(9)
        assertEquals("bxdy", upcoming(queue))
        queue.shuffled = true
        queue.shuffled = false
        assertEquals("bxdy", upcoming(queue))
        assertEquals("d", queue.skipToUpcoming(2))
        assertEquals("y", upcoming(queue))
    }

    @Test fun `takes the same song twice`() {
        val queue = Queue(listOf("a", "a", "b"))
        queue.removeUpcoming(0)
        assertEquals("a", queue.current)
        assertEquals("b", upcoming(queue))
    }

    @Test fun `adds after the end`() {
        val queue = Queue(emptyList<String>(), shuffled = true)
        assertNull(queue.current)
        assertNull(queue.skipToNext())
        queue.playNext("a")
        assertEquals("a", queue.current)
    }
}
