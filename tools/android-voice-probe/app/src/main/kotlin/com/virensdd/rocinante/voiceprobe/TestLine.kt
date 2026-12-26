package com.virensdd.rocinante.voiceprobe

/** A line to say, with the cue the app reads first. From the Quijote scene in rocinante-ios. */
data class TestLine(val kind: String, val cue: String, val text: String)

val testLines = listOf(
    TestLine(
        "Muy corta",
        "Treinta o pocos más desaforados gigantes, con quien pienso hacer batalla.",
        "¿Qué gigantes?",
    ),
    TestLine(
        "Corta",
        "Ha vuelto estos gigantes en molinos por quitarme la gloria de su vencimiento.",
        "Dios lo haga como puede.",
    ),
    TestLine(
        "Castellano antiguo",
        "El viento la volvió con tanta furia que hizo la lanza pedazos.",
        "¡Válame Dios! ¿No le dije yo a vuestra merced que mirase bien lo que hacía, que no eran sino molinos de viento?",
    ),
    TestLine(
        "Con pausas",
        "Aquellos bultos negros deben de ser encantadores.",
        "Peor será esto que los molinos de viento. Mire, señor, que aquellos son frailes de San Benito, y el coche debe de ser de alguna gente pasajera. Mire bien lo que hace, no sea el diablo que le engañe.",
    ),
    TestLine(
        "Larga",
        "Aquellos que allí ves, de los brazos largos.",
        "Mire vuestra merced que aquellos que allí se parecen no son gigantes, sino molinos de viento, y lo que en ellos parecen brazos son las aspas, que, volteadas del viento, hacen andar la piedra del molino.",
    ),
    TestLine(
        "Con números y nombres",
        "¿Qué se descubre en aquel campo?",
        "En esto, descubrieron treinta o cuarenta molinos de viento que hay en aquel campo, y así como don Quijote los vio, habló a su escudero.",
    ),
)
