package org.godotengine.plugin.naoyunbci

import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

internal data class EegPacket(
    val side: Side,
    val leadOff: Int,
    val packetCount: Int,
    val samples: FloatArray,
) {
    enum class Side { LEFT, RIGHT }
}

internal object EegDataParser {
    fun parse(data: ByteArray, side: EegPacket.Side): EegPacket? {
        if (data.size < 10 || !BleProtocol.isHeader(data, 0)) return null
        if (data[data.size - 3] != 0x55.toByte() || data[data.size - 2] != 0xAA.toByte()) {
            return null
        }
        if (crc8Maxim(data, data.size - 1) != (data.last().toInt() and 0xff)) return null

        val expectedSide = if (side == EegPacket.Side.LEFT) 0 else 1
        if ((data[3].toInt() and 0xff) != expectedSide) return null

        val lengthField = data[4].toInt() and 0xff
        val payloadLength = when {
            data.size == lengthField + 10 && lengthField % 3 == 0 -> lengthField
            data.size == lengthField * 3 + 10 -> lengthField * 3
            data.size == lengthField + 8 && (lengthField - 2) % 3 == 0 -> lengthField - 2
            else -> return null
        }
        if (payloadLength <= 0 || payloadLength % 3 != 0) return null
        val payloadEnd = 5 + payloadLength
        if (payloadEnd > data.size - 5) return null

        val samples = FloatArray(payloadLength / 3)
        var offset = 5
        var target = 0
        while (offset + 2 < payloadEnd) {
            val b0 = data[offset].toInt() and 0xff
            val b1 = data[offset + 1].toInt() and 0xff
            val b2 = data[offset + 2].toInt() and 0xff
            var signed24 = (b2 shl 16) or (b1 shl 8) or b0
            if ((signed24 and (1 shl 23)) != 0) signed24 -= 1 shl 24
            samples[target++] = (
                signed24.toDouble() * BleProtocol.MAX_MILLI_VOLT *
                    BleProtocol.MAGNIFICATION / BleProtocol.FULL_RANGE_DATA
                ).toFloat()
            offset += 3
        }
        return EegPacket(
            side = side,
            leadOff = data[data.size - 5].toInt() and 0xff,
            packetCount = data[data.size - 4].toInt() and 0xff,
            samples = samples,
        )
    }

    fun crc8Maxim(data: ByteArray, length: Int): Int {
        var crc = 0
        for (index in 0 until length) {
            crc = crc xor (data[index].toInt() and 0xff)
            repeat(8) {
                crc = if ((crc and 1) != 0) (crc shr 1) xor 0x8c else crc shr 1
            }
        }
        return crc
    }
}

internal class EegPacketAssembler {
    private var pending = ByteArray(0)

    fun append(chunk: ByteArray): List<ByteArray> {
        if (chunk.isEmpty()) return emptyList()
        pending = (pending + chunk).takeLast(MAX_PENDING_BYTES).toByteArray()
        val packets = mutableListOf<ByteArray>()
        while (pending.size >= 2) {
            val header = findHeader(pending)
            if (header < 0) {
                pending = pending.takeLast(1).toByteArray()
                break
            }
            if (header > 0) pending = pending.copyOfRange(header, pending.size)
            if (pending.size < 5) break

            val lengthField = pending[4].toInt() and 0xff
            val candidates = listOf(
                lengthField + 10,
                lengthField * 3 + 10,
                lengthField + 8,
            ).distinct().filter { it in MIN_PACKET_BYTES..MAX_PACKET_BYTES }
            if (candidates.isEmpty()) {
                pending = pending.copyOfRange(1, pending.size)
                continue
            }
            val complete = candidates
                .filter { pending.size >= it }
                .firstOrNull { isCompletePacket(pending, it) }
            when {
                complete != null -> {
                    packets += pending.copyOfRange(0, complete)
                    pending = pending.copyOfRange(complete, pending.size)
                }
                pending.size < candidates.max() -> break
                else -> pending = pending.copyOfRange(1, pending.size)
            }
        }
        return packets
    }

    fun reset() {
        pending = ByteArray(0)
    }

    private fun findHeader(data: ByteArray): Int {
        for (index in 0 until data.lastIndex) {
            if (BleProtocol.isHeader(data, index)) return index
        }
        return -1
    }

    private fun isCompletePacket(data: ByteArray, length: Int): Boolean =
        length >= MIN_PACKET_BYTES &&
            data[length - 3] == 0x55.toByte() &&
            data[length - 2] == 0xAA.toByte() &&
            EegDataParser.crc8Maxim(data, length - 1) == (data[length - 1].toInt() and 0xff)

    private companion object {
        const val MIN_PACKET_BYTES = 10
        const val MAX_PACKET_BYTES = 265
        const val MAX_PENDING_BYTES = 4096
    }
}

internal class EegStereoPacketAligner(private val maxPendingPerSide: Int = 8) {
    data class StereoPacket(
        val counter: Int,
        val left: FloatArray,
        val right: FloatArray,
        val missingPairs: Int,
    )

    data class Stats(
        val leftReceived: Long,
        val rightReceived: Long,
        val exactMatches: Long,
        val resyncMatches: Long,
        val leftDropped: Long,
        val rightDropped: Long,
        val pendingLeft: Int,
        val pendingRight: Int,
        val lastLeftCounter: Int?,
        val lastRightCounter: Int?,
        val lastMatchedCounter: Int?,
        val missingPairs: Long,
    ) {
        val matches: Long get() = exactMatches + resyncMatches
    }

    private val pendingLeft = LinkedHashMap<Int, FloatArray>()
    private val pendingRight = LinkedHashMap<Int, FloatArray>()
    private var leftReceived = 0L
    private var rightReceived = 0L
    private var exactMatches = 0L
    private var resyncMatches = 0L
    private var leftDropped = 0L
    private var rightDropped = 0L
    private var missingPairs = 0L
    private var lastLeftCounter: Int? = null
    private var lastRightCounter: Int? = null
    private var lastMatchedCounter: Int? = null

    @Synchronized
    fun append(packet: EegPacket): StereoPacket? {
        val isLeft = packet.side == EegPacket.Side.LEFT
        val own = if (isLeft) pendingLeft else pendingRight
        val other = if (isLeft) pendingRight else pendingLeft
        if (isLeft) {
            leftReceived++
            lastLeftCounter = packet.packetCount
        } else {
            rightReceived++
            lastRightCounter = packet.packetCount
        }
        if (own.put(packet.packetCount, packet.samples) != null) recordDrop(isLeft)
        val matching = other.remove(packet.packetCount)
        if (matching == null) {
            trim(own, isLeft)
            return null
        }
        own.remove(packet.packetCount)
        return if (isLeft) {
            buildStereo(packet.packetCount, packet.samples, matching)
        } else {
            buildStereo(packet.packetCount, matching, packet.samples)
        }
    }

    @Synchronized
    fun stats() = Stats(
        leftReceived, rightReceived, exactMatches, resyncMatches,
        leftDropped, rightDropped, pendingLeft.size, pendingRight.size,
        lastLeftCounter, lastRightCounter, lastMatchedCounter, missingPairs,
    )

    @Synchronized
    fun reset() {
        pendingLeft.clear()
        pendingRight.clear()
        leftReceived = 0L
        rightReceived = 0L
        exactMatches = 0L
        resyncMatches = 0L
        leftDropped = 0L
        rightDropped = 0L
        missingPairs = 0L
        lastLeftCounter = null
        lastRightCounter = null
        lastMatchedCounter = null
    }

    private fun buildStereo(counter: Int, left: FloatArray, right: FloatArray): StereoPacket? {
        val size = minOf(left.size, right.size)
        if (size <= 0) return null
        val distance = lastMatchedCounter?.let { (counter - it) and 0xff }
        if (distance != null && (distance == 0 || distance > 127)) {
            leftDropped++
            rightDropped++
            return null
        }
        val missing = if (distance != null && distance > 1) distance - 1 else 0
        if (missing > 0) {
            resyncMatches++
            missingPairs += missing.toLong()
        } else {
            exactMatches++
        }
        lastMatchedCounter = counter
        return StereoPacket(
            counter,
            if (left.size == size) left else left.copyOf(size),
            if (right.size == size) right else right.copyOf(size),
            missing,
        )
    }

    private fun trim(pending: LinkedHashMap<Int, FloatArray>, isLeft: Boolean) {
        while (pending.size > maxPendingPerSide) {
            pending.remove(pending.entries.first().key)
            recordDrop(isLeft)
        }
    }

    private fun recordDrop(isLeft: Boolean) {
        if (isLeft) leftDropped++ else rightDropped++
    }
}

internal class StereoRingBuffer(
    seconds: Int = 30,
    private val sampleRate: Int = BleProtocol.SAMPLE_RATE,
) {
    private val capacity = seconds * sampleRate
    private val lock = ReentrantLock()
    private var left = FloatArray(capacity)
    private var right = FloatArray(capacity)
    private var count = 0

    fun push(leftValues: FloatArray, rightValues: FloatArray) = lock.withLock {
        val size = minOf(leftValues.size, rightValues.size)
        for (index in 0 until size) {
            val target = (count + index) % capacity
            left[target] = leftValues[index]
            right[target] = rightValues[index]
        }
        count += size
    }

    fun count(): Int = lock.withLock { count }

    fun recent(seconds: Float): Pair<FloatArray, FloatArray> = lock.withLock {
        val size = (seconds * sampleRate).toInt().coerceIn(0, minOf(count, capacity))
        val leftCopy = FloatArray(size)
        val rightCopy = FloatArray(size)
        for (index in 0 until size) {
            val source = (count - size + index) % capacity
            leftCopy[index] = left[source]
            rightCopy[index] = right[source]
        }
        leftCopy to rightCopy
    }

    fun reset() = lock.withLock {
        left = FloatArray(capacity)
        right = FloatArray(capacity)
        count = 0
    }
}
