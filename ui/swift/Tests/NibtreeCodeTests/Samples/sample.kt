@file:JvmName("Orders")
package org.nibtree.orders

import kotlin.math.*
import java.util.UUID as Id

/** An order. /* Comments may hold comments. */ Still one. */
@Entity(name = "orders")
data class Order<T : Comparable<T>>(val id: Id, var total: Double = 0.0) : Base(), Store<T> {
    companion object {
        const val LIMIT = 0x1F_FFuL
        private val MASK = 0b1010_0001
        val sizes = intArrayOf(1, 2_000, 3u, 4L)
        val rates = listOf(1.5e-3, .5f, 1.5E+10, 7F, 0xZ, 0b2)
    }

    // A line of its own.
    @Volatile private var count: Int = 0
    private lateinit var größe: String
    val `a name`: Any? = null

    override fun toString(): String = "Order $id: ${items.map { it.name }} \"quoted\" \$5 \\"

    inline fun <reified R> each(crossinline make: (T) -> R?): List<R> {
        for (item in items.filterNot { it.isDone }) {
            if (item !is Done && count >= 10 || !item.ready) continue
            sizes[count] += item.size * -1 / 2 % 3
            out.add(make(item) ?: return emptyList())
        }
        return when (count) {
            in 0..9 -> out.toList()
            else -> throw IllegalStateException("too many: $count")
        }
    }

    suspend fun load(url: String) = withContext(Dispatchers.IO) {
        val text = """
            {"id": "$id", "path": "C:\temp", "sum": ${total + 1}}
            "" and "quotes"
        """.trimIndent()
        client.post(url, text, 'x', '\'', '\n')
    }

    /* A block
     * over lines */ val after = this.count
    val empty = "" + ""
}

sealed interface State { object Empty : State; class Full(val order: Order<Int>) : State }

typealias Handler = (Order<String>) -> Unit

fun <T> Order<T>.`is big`(): Boolean = total > 100 && true != false
operator fun Order<*>.plus(other: Order<*>) = this
infix fun Int.times(names: Array<String>): Unit = names.forEach { println("日本 $it") }
annotation class Entity(val name: String)
enum class Tone { WARM, COLD; fun next() = values()[(ordinal + 1) % values().size] }
val slash = a / b //comment
val ops = a?.b!!.c ?: d..e
val label = run outer@{ return@outer 1 }
val end = "one line only, as it never ends
val next = "a ${ never closes
val wrong = 'a letter that never
ends' + 1
/* never ends /* two deep */
val gone = """
