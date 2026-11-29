package aiux.elements.model

import kotlin.math.roundToInt
import kotlin.math.roundToLong
import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

// Wire numbers are JavaScript numbers, so a count or duration may arrive as 1234.5. Whole number
// fields round it, instead of failing and blanking the element.

internal object AIERoundedIntSerializer : KSerializer<Int> {
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("aiux.elements.RoundedInt", PrimitiveKind.INT)

    override fun serialize(encoder: Encoder, value: Int) = encoder.encodeInt(value)

    override fun deserialize(decoder: Decoder): Int = decoder.decodeDouble().roundToInt()
}

internal object AIERoundedLongSerializer : KSerializer<Long> {
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("aiux.elements.RoundedLong", PrimitiveKind.LONG)

    override fun serialize(encoder: Encoder, value: Long) = encoder.encodeLong(value)

    override fun deserialize(decoder: Decoder): Long = decoder.decodeDouble().roundToLong()
}
