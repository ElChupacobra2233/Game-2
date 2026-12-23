"""Who writes in this county and with what. A typewriter, the hands, their pens.

No letter here comes out of a printer's case. The typewriter and the handwriting
are kept as strokes and struck or drawn anew each time, so a letter never comes
out twice the same. A stroke is a list of points in thousandths of the size with
the baseline at 0. "~" bends it through its points, "@" is an arc (centre, radii,
two angles) and "." a dot. Only Kit's hand is a font, the one on her other notes.
"""
from functools import lru_cache
import math
import unicodedata
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

# Typebars of the Royal in the exchange and of its successor on the night desk.
# Every letter takes six tenths of its size and stands on slabs. Zero is plain.
TYPEBARS = {
    "A": "62,0 292,572|306,572 540,0|146,572 306,572|142,196 458,196|8,0 192,0|414,0 594,0",
    "B": "132,0 132,568|44,568 330,568|@330,436,128,132,90,-90|132,304 350,304|@350,152,158,152,90,-90|350,0 44,0",
    "C": "@312,284,228,294,44,318|500,408 500,572",
    "D": "122,0 122,568|40,568 288,568|@288,284,246,284,90,-90|288,0 40,0",
    "E": "142,0 142,568|50,568 522,568 522,424|142,300 356,300|356,372 356,228|50,0 542,0 542,172",
    "F": "152,0 152,568|60,568 532,568 532,424|152,290 372,290|372,362 372,218|60,0 336,0",
    "G": "@312,284,232,294,46,318|500,414 500,572|356,258 566,258|522,258 522,58",
    "H": "112,0 112,568|488,0 488,568|112,298 488,298|34,568 206,568|394,568 566,568|34,0 206,0|394,0 566,0",
    "I": "300,0 300,568|118,568 482,568|118,0 482,0",
    "J": "~424,568 424,180 380,40 236,-14 96,44 62,196|250,568 566,568",
    "K": "122,0 122,568|38,568 226,568|38,0 226,0|478,568 124,236|~236,340 330,312 420,140 506,0|390,568 560,568|486,0 580,0",
    "L": "198,0 198,568|78,568 336,568|68,0 530,0 530,196",
    "M": "88,0 88,568|512,0 512,568|14,568 102,568 300,214 498,568 586,568|14,0 196,0|404,0 586,0",
    "N": "108,0 108,568|26,568 122,568 482,0|482,0 482,568|374,568 572,568|26,0 214,0",
    "O": "@300,284,242,294,0,360",
    "P": "132,0 132,568|48,568 344,568|@344,408,166,160,90,-90|344,248 132,248|48,0 300,0",
    "Q": "@300,284,242,294,0,360|~244,-10 168,-112 270,-78 380,-116 500,-72",
    "R": "122,0 122,568|40,568 318,568|@318,422,150,146,90,-90|318,276 122,276|40,0 226,0|~318,276 410,210 462,60 504,0 586,0",
    "S": "~470,434 420,540 300,580 172,546 122,444 172,346 300,296 432,250 492,150 440,40 302,-12 162,22 106,134|478,418 478,572|100,-4 100,150",
    "T": "300,0 300,568|66,420 66,568 534,568 534,420|176,0 424,0",
    "U": "~106,568 106,210 160,50 300,-14 440,50 494,210 494,568|22,568 212,568|388,568 578,568",
    "V": "76,568 300,0 524,568|6,568 194,568|406,568 594,568",
    "W": "72,568 160,0 300,392 440,0 528,568|2,568 180,568|420,568 598,568",
    "X": "92,568 506,0|508,568 94,0|28,568 200,568|400,568 572,568|24,0 206,0|394,0 576,0",
    "Y": "84,568 300,276 516,568|300,276 300,0|16,568 190,568|410,568 584,568|184,0 416,0",
    "Z": "114,420 114,568 482,568 102,0 506,0 506,168",
    "a": "~126,366 196,420 312,438 412,398 440,304 440,190 438,70 470,6 562,0|~440,250 330,258 196,240 98,186 78,112 116,34 214,-12 334,16 440,104",
    "b": "118,0 118,618|36,618 118,618|36,0 118,0|@322,213,206,226,0,360",
    "c": "@312,213,220,228,44,322|496,284 496,426",
    "d": "470,0 470,618|384,618 470,618|470,0 556,0|@270,213,206,226,0,360",
    "e": "82,222 520,222|@302,213,220,228,2,318",
    "f": "~258,0 258,430 276,556 352,612 440,618 512,600|104,424 466,424|104,0 452,0",
    "g": "@270,213,206,226,0,360|~470,424 470,40 456,-92 380,-164 250,-172 146,-168|470,424 562,424",
    "h": "118,0 118,618|36,618 118,618|36,0 204,0|~118,300 188,400 300,440 420,404 468,290 468,0|392,0 550,0",
    "i": "150,424 302,424 302,0|94,0 508,0|.296,588",
    "j": "156,424 392,424|~392,424 392,-20 362,-124 260,-172 108,-166|.384,588",
    "k": "142,0 142,618|52,618 142,618|52,0 214,0|452,424 146,166|268,268 478,0|368,424 532,424|396,0 556,0",
    "l": "140,618 302,618 302,0|94,0 508,0",
    "m": "78,0 78,424|8,424 78,424|8,0 146,0|~78,320 126,404 196,440 268,404 300,310 300,0|300,0 360,0|~300,320 350,404 418,440 490,404 520,310 520,0|520,0 594,0",
    "n": "118,0 118,424|36,424 118,424|36,0 204,0|~118,300 188,400 300,440 420,404 468,290 468,0|392,0 550,0",
    "o": "@300,213,222,226,0,360",
    "p": "118,-170 118,424|36,424 118,424|36,-170 262,-170|@322,213,206,226,0,360",
    "q": "470,-170 470,424|470,424 556,424|330,-170 556,-170|@270,213,206,226,0,360",
    "r": "204,0 204,424|82,424 204,424|82,0 442,0|~204,262 276,370 374,434 470,432 524,396",
    "s": "~438,322 398,404 300,438 190,416 142,340 186,262 300,230 424,196 474,114 424,24 302,-12 172,12 112,96|446,312 446,428|106,-4 106,110",
    "t": "~206,560 206,130 232,26 330,-12 440,2 520,46|88,424 456,424",
    "u": "36,424 118,424|~118,424 118,130 156,24 256,-12 372,24 470,126|470,424 470,0|388,424 470,424|470,0 556,0",
    "v": "88,424 300,0 512,424|16,424 188,424|412,424 584,424",
    "w": "82,424 172,0 300,300 428,0 518,424|8,424 172,424|428,424 592,424",
    "x": "112,424 492,0|488,424 108,0|38,424 206,424|394,424 562,424|30,0 214,0|386,0 570,0",
    "y": "88,424 306,0|512,424 226,-170|16,424 188,424|412,424 584,424|96,-170 312,-170",
    "z": "118,306 118,424 474,424 110,0 492,0 492,122",
    "0": "@300,290,192,302,0,360",
    "1": "124,492 302,590 302,0|116,0 488,0",
    "2": "~116,428 150,540 282,594 422,552 468,440 424,326 300,196 104,0|104,0 488,0 488,76",
    "3": "~126,528 270,594 420,548 458,438 400,340 262,312|~262,312 430,284 492,160 432,30 284,-12 98,44",
    "4": "392,0 392,590 86,186 502,186|286,0 496,0",
    "5": "446,584 158,584 158,322|~158,322 280,366 418,332 490,202 432,42 290,-12 102,48",
    "6": "~486,560 344,574 206,482 132,310 122,190|@306,182,184,194,0,360",
    "7": "108,470 108,582 484,582 246,0",
    "8": "@300,442,156,152,0,360|@300,142,186,154,0,360",
    "9": "@294,408,184,194,0,360|~478,404 468,272 396,98 258,8 114,18",
    ".": ".300,26", ",": "~322,40 316,-30 246,-124|.318,30", ":": ".300,26|.300,384",
    ";": "~322,40 316,-30 246,-124|.318,30|.310,384", "!": "300,580 300,170|.300,26",
    "?": "~132,440 170,548 300,590 430,540 452,430 390,320 300,260 300,160|.300,26",
    "-": "112,244 488,244", "–": "76,244 524,244", "—": "0,244 600,244", "_": "0,-110 600,-110",
    "/": "478,650 122,-84", "\\": "122,650 478,-84", "(": "~420,650 270,480 226,283 270,86 420,-84",
    ")": "~180,650 330,480 374,283 330,86 180,-84", "+": "300,470 300,20|76,244 524,244",
    "=": "84,330 516,330|84,160 516,160", "’": "~318,612 312,540 262,452", "‘": "~282,452 288,524 338,612",
    "'": "300,612 300,440", "“": "~190,440 196,512 246,612|~350,440 356,512 406,612",
    "”": "~244,612 238,540 188,440|~404,612 398,540 348,440", '"': "214,612 214,440|386,612 386,440",
    "•": "*300,262", "·": ".300,262", "°": "@300,480,96,100,0,360", "%": "480,600 120,-30|@164,468,92,104,0,360|@436,100,92,104,0,360",
    "&": "~520,220 460,60 330,-12 190,0 116,100 150,214 270,300 372,392 362,492 280,530 196,478 210,360 330,190 520,0",
    "#": "250,600 190,0|430,600 370,0|96,400 536,400|76,200 516,200", "*": "300,560 300,300|180,496 420,364|180,364 420,496",
    "$": "~470,434 420,520 300,552 172,520 122,434 172,346 300,296 432,250 492,150 440,60 302,14 162,42 106,134|300,640 300,-70",
    "º": "@300,470,110,120,0,360|190,290 410,290",
}
ACCENTS = {"á": "a", "é": "e", "í": "ı", "ó": "o", "ú": "u", "Á": "A", "É": "E"}
TYPEBARS["ı"] = TYPEBARS["i"].rsplit("|", 1)[0]

# Capitals and small letters set down one by one, by somebody in a hurry.
PRINTED = {
    "a": (300, "~240,262 152,300 62,222 60,84 128,0 214,58 246,214|248,300 240,66 276,2"),
    "b": (285, "72,640 64,4|~66,170 142,298 240,236 244,92 158,0 66,46"),
    "c": (258, "~230,246 152,300 66,222 64,82 148,0 242,52"),
    "d": (300, "~238,226 152,300 62,212 64,72 140,0 230,84|244,640 240,0"),
    "e": (276, "~58,150 236,168 226,262 150,306 66,232 64,82 150,0 250,56"),
    "f": (212, "~222,586 154,640 102,560 96,300 92,0|16,306 204,322"),
    "g": (300, "~238,240 152,300 62,212 64,82 138,14 232,92|~246,300 240,0 208,-190 120,-232 38,-172"),
    "h": (292, "72,640 64,0|~66,166 142,296 226,250 236,120 238,0"),
    "i": (130, "62,300 60,0|.66,440"),
    "j": (152, "~92,300 90,-80 48,-204 -24,-186|.96,440"),
    "k": (264, "72,640 64,0|232,300 72,122|122,168 250,0"),
    "l": (136, "~68,640 62,66 106,2"),
    "m": (376, "62,300 60,0|~60,178 122,294 182,250 186,0|~186,178 248,294 312,250 318,0"),
    "n": (292, "64,300 60,0|~62,168 142,294 226,250 236,0"),
    "o": (300, "~160,302 66,234 60,86 148,0 238,68 246,216 146,304"),
    "p": (290, "64,300 56,-240|~62,186 142,300 240,240 238,92 148,0 60,48"),
    "q": (300, "~238,240 152,300 62,212 64,82 138,2 232,92|244,300 238,-230 286,-190"),
    "r": (218, "64,300 60,0|~62,156 122,270 214,288"),
    "s": (252, "~212,246 140,306 66,250 92,170 190,130 216,62 140,0 48,46"),
    "t": (222, "~112,520 104,84 148,0 214,24|18,306 214,326"),
    "u": (304, "~64,300 60,92 130,0 218,58 242,186|246,300 242,0"),
    "v": (284, "50,300 142,0 242,302"), "w": (386, "42,300 110,0 192,226 272,0 350,302"),
    "x": (272, "50,300 234,0|236,300 44,0"), "y": (286, "52,300 148,18|254,302 92,-232"),
    "z": (282, "50,290 234,294 46,4 244,8"),
    "A": (372, "28,0 192,622 344,0|92,222 292,226"), "B": (340, "76,618 72,0|~74,614 230,600 262,470 80,330|~80,330 280,300 296,90 72,2"),
    "C": (362, "~332,516 222,624 72,498 62,152 192,0 344,92"), "D": (372, "76,618 72,0|~72,616 270,560 330,310 260,50 72,0"),
    "E": (330, "302,612 80,616 74,0 314,6|76,312 264,318"), "F": (316, "302,612 80,616 74,0|76,312 260,318"),
    "G": (384, "~332,516 222,624 72,498 62,152 192,0 330,70 336,270|336,270 214,268"),
    "H": (376, "76,618 70,0|316,622 312,0|72,310 314,316"), "I": (146, "74,620 70,0"),
    "J": (290, "~230,620 224,140 140,0 40,90"), "K": (348, "76,618 72,0|312,618 76,280|140,340 326,0"),
    "L": (312, "82,620 74,6 306,2"), "M": (448, "60,0 82,620 224,204 364,622 390,0"),
    "N": (398, "72,0 78,620 322,12 328,622"), "O": (404, "~210,624 72,500 66,140 200,0 338,130 340,480 190,626"),
    "P": (334, "76,618 72,0|~74,612 256,600 286,440 76,310"), "Q": (404, "~210,624 72,500 66,140 200,0 338,130 340,480 190,626|230,140 372,-40"),
    "R": (354, "76,618 72,0|~74,612 256,600 280,450 78,316|150,318 330,0"),
    "S": (330, "~288,520 200,624 80,540 110,390 250,280 288,130 180,0 48,84"), "T": (352, "18,608 340,622|184,614 176,0"),
    "U": (372, "~72,620 68,160 180,0 300,120 316,620"), "V": (352, "40,620 184,0 336,622"),
    "W": (500, "40,620 134,0 250,420 360,0 466,622"), "X": (346, "46,620 320,0|320,622 38,0"),
    "Y": (338, "40,620 180,330|320,622 160,0"), "Z": (344, "50,610 312,614 40,6 326,10"),
    "0": (330, "~180,600 70,470 64,130 170,0 268,120 266,480 160,604"), "1": (190, "50,470 122,600 114,0"),
    "2": (320, "~60,470 160,602 262,500 210,300 50,8|50,8 282,14"), "3": (310, "~56,560 180,604 246,480 120,330|~120,330 270,250 210,20 44,50"),
    "4": (330, "~200,604 48,220 292,232|226,400 216,0"), "5": (310, "264,598 92,600 80,350|~80,350 220,370 270,190 170,0 48,50"),
    "6": (310, "~236,590 100,420 60,170 140,0 254,110 200,280 70,200"), "7": (300, "46,592 270,598 110,0"),
    "8": (310, "~240,520 150,604 70,490 200,300 250,120 150,0 56,120 120,310 230,440 240,520"), "9": (310, "~250,440 160,300 66,430 130,590 246,540 240,260 170,0"),
    ".": (120, ".56,14"), ",": (124, "~70,30 62,-30 26,-96"), ":": (120, ".56,14|.60,260"), "’": (96, "~56,640 52,570 24,500"),
    "?": (268, "~50,480 140,600 234,500 140,320 132,180|.130,14"), "!": (130, "74,620 62,180|.58,14"),
    "-": (220, "36,220 190,226"), "–": (300, "30,220 270,228"), "—": (470, "20,214 440,232"), "/": (260, "240,680 30,-60"),
    "“": (190, "~36,500 44,570 80,640|~116,500 124,570 160,640"), "”": (190, "~66,640 60,570 26,500|~146,640 140,570 106,500"),
    "•": (170, ".80,240"), "&": (380, "~340,240 220,0 80,60 90,230 250,430 210,590 110,500 170,260 350,0"),
}

# The Palmer hand every exchange operator was taught. The letters of a word run
# into each other, so each begins where the last one lets go of the line.
CURSIVE = {
    "a": (300, "~70,120 160,262 226,284 146,300 62,214 62,76 128,2 206,78 246,276 240,130 262,14 316,58"),
    "b": (302, "~52,120 150,420 176,650 134,742 92,640 78,300 92,62 158,0 226,86 230,262 262,226 316,262"),
    "c": (236, "~64,130 164,286 206,256 146,300 62,204 72,54 150,0 246,62"),
    "d": (314, "~70,120 160,262 226,284 146,300 62,214 62,76 128,2 206,78 250,400 276,690 252,400 240,120 266,12 328,60"),
    "e": (218, "~54,72 154,184 172,276 112,306 58,204 72,52 142,0 232,62"),
    "f": (232, "~54,96 160,430 184,670 142,744 108,620 100,200 88,-190 106,-352 148,-318 154,-110 122,14 178,30 246,64"),
    "g": (292, "~70,120 160,262 226,284 146,300 62,214 62,76 128,2 206,78 244,276 236,0 206,-262 138,-348 96,-280 170,-100 306,60"),
    "h": (290, "~50,120 146,420 174,650 132,742 90,640 74,300 64,2 92,160 172,288 224,246 220,100 240,8 304,58"),
    "i": (178, "~58,120 118,288 108,120 130,8 192,58|.140,424"),
    "j": (182, "~58,120 120,288 114,0 88,-262 34,-348 0,-276 70,-90 196,58|.144,424"),
    "k": (288, "~50,120 146,420 174,650 132,742 90,640 74,300 64,2 90,166 180,296 208,228 108,154 184,60 230,0 302,58"),
    "l": (204, "~50,120 150,430 178,660 136,744 94,620 78,250 104,20 164,8 218,62"),
    "m": (400, "~48,190 86,288 74,2 98,184 176,292 206,220 192,2 216,190 296,292 330,220 318,60 344,6 414,58"),
    "n": (290, "~48,190 86,288 74,2 98,180 182,292 220,220 208,60 232,6 304,58"),
    "o": (266, "~64,140 152,290 92,250 56,130 108,4 192,42 220,180 156,292 196,242 280,262"),
    "p": (296, "~50,160 98,296 74,0 50,-330 72,-90 108,206 190,298 246,200 218,42 136,10 220,10 310,58"),
    "q": (292, "~70,120 160,262 226,284 146,300 62,214 62,76 128,2 206,78 244,276 230,0 214,-300 262,-326 258,-140 306,58"),
    "r": (238, "~50,140 92,314 112,284 184,268 186,120 198,14 252,58"),
    "s": (226, "~52,104 134,306 154,220 176,84 116,0 60,32 140,12 240,60"),
    "t": (210, "~52,120 132,380 154,540 134,300 130,80 160,6 224,58|=54,372 262,396"),
    "u": (312, "~52,130 104,288 88,92 142,0 214,110 248,288 236,100 260,8 326,58"),
    "v": (290, "~50,190 98,288 124,120 156,6 222,150 230,284 254,240 304,262"),
    "w": (404, "~52,130 98,288 90,82 142,0 200,110 222,276 220,82 270,0 336,130 344,284 368,242 418,262"),
    "x": (250, "~50,190 106,286 150,150 186,14 264,58|=236,288 58,2"),
    "y": (302, "~52,130 104,288 90,110 142,6 214,120 246,288 236,0 206,-262 138,-348 96,-280 170,-100 316,60"),
    "z": (240, "~50,190 114,292 160,220 88,62 62,4 142,18 158,-120 106,-320 52,-284 114,-80 254,58"),
    "I": (292, "~40,520 130,700 238,742 232,500 186,160 96,0 14,64 116,124 262,96"),
    "A": (384, "~16,40 110,200 296,736 312,300 330,24 398,58|=140,262 372,296"),
    "R": (424, "120,650 104,300 82,0|~36,590 140,732 292,756 354,620 282,456 164,404 254,300 324,64 372,2 438,58"),
    "M": (486, "~26,500 74,716 84,300 74,0 106,350 196,700 232,640 232,0 264,350 372,704 408,600 398,80 426,2 500,58"),
    "C": (344, "~318,630 244,746 120,650 62,350 110,60 240,0 358,96"), "B": (380, "130,650 104,300 84,0|~36,590 140,732 290,750 330,610 180,400|~180,400 330,330 320,80 200,-4 70,60"),
    "E": (308, "~288,642 196,746 92,660 146,440 220,412 90,350 52,150 146,0 322,96"),
    "J": (304, "~50,520 150,722 262,736 226,300 168,-240 80,-346 32,-240 190,0 318,60"),
    "L": (330, "~56,400 196,500 280,682 216,746 158,560 146,200 72,10 42,68 172,30 344,24"),
    "P": (366, "126,650 106,300 78,0|~36,590 146,732 312,746 366,600 282,436 150,404"),
    "S": (312, "~34,30 194,250 290,596 236,746 160,650 224,450 278,200 194,8 62,58 196,118 326,60"),
    "T": (316, "~54,580 124,716 240,676 386,744|~262,690 234,300 176,30 80,20 58,96"),
    "F": (316, "~54,580 124,716 240,676 386,744|~262,690 234,300 176,30 80,20 58,96|=120,372 330,396"),
}
CURSIVE["H"] = (400, "~40,590 118,732 130,300 66,0|~338,742 292,300 276,60 330,8 404,58|=104,372 326,396")
CURSIVE["W"] = (520, "~30,590 104,730 128,300 160,0 236,300 280,560 300,200 344,0 420,320 490,742")
CURSIVE = {**PRINTED, **CURSIVE}


@lru_cache(maxsize=None)
def strokes(table, key):
    """Points of each stroke, whether it bends, and the thickness of a dot."""
    text = {"type": TYPEBARS, "print": PRINTED, "cursive": CURSIVE}[table][key]
    text = text if isinstance(text, str) else text[1]
    result = []
    for part in text.split("|"):
        kind = part[0] if part[0] in "~@.*=" else ""
        numbers = part[len(kind):]
        if kind == "@":
            cx, cy, rx, ry, a, b = map(float, numbers.split(","))
            t = np.radians(np.linspace(a, b, max(9, round(abs(b-a)/7))))
            result.append(("", np.stack([cx+rx*np.cos(t), cy+ry*np.sin(t)], 1)))
        else:
            result.append((kind, np.array([[float(n) for n in pair.split(",")] for pair in numbers.split()])))
    return result


def bend(points, steps=9):
    """A Catmull-Rom curve through the points, denser where they are far apart."""
    if len(points) < 3:
        return points
    v = np.vstack([points[:1], points, points[-1:]])
    t = (np.arange(steps)/steps)[:, None]
    out = []
    for a, b, c, d in zip(v, v[1:], v[2:], v[3:]):
        out.append((2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)/2)
    return np.vstack(out+[points[-1:]])


@lru_cache(maxsize=None)
def cloud(seed, h, w, scale):
    """Even noise with a unit spread, soft over that many printer dots."""
    z = np.random.default_rng(seed).standard_normal((h, w)).astype("f")
    z = gaussian_filter(z, scale, mode="wrap")
    return z/z.std()


def grit(rng, shape, scale, tile=512):
    """A patch of that noise from anywhere on a roll of it."""
    roll = cloud(int(scale*100), tile, tile, scale)
    y, x = (int(rng.integers(0, tile)) for _ in range(2))
    rows, cols = (np.arange(n)+at for n, at in zip(shape, (y, x)))
    return roll[np.ix_(rows % tile, cols % tile)]


def soak(sheet, mask, corner, color):
    """Lay ink of one colour on the sheet, as dense as the mask says."""
    x, y = corner
    ink = Image.fromarray(np.uint8(np.clip(mask, 0, 1)*255))
    sheet.img.paste(color, (x, y, x+ink.width, y+ink.height), ink)


# ---- The typewriter ------------------------------------------------------------

@lru_cache(maxsize=None)
def typebar(key, size, weight):
    """One letter as it is cast, on a square of 1.9 sizes, four times too large."""
    k = 4*size/1000
    n = round(7.6*size)
    im = Image.new("L", (n, n))
    d = ImageDraw.Draw(im)
    w = weight*k
    base = ACCENTS.get(key, key)
    parts = list(strokes("type", base))
    if key in ACCENTS:
        top = 700 if key.isupper() else 560
        parts.append(("", np.array([[250., top], [370., top+110]])))

    def dab(p, r):
        d.ellipse((p[0]-r, p[1]-r, p[0]+r, p[1]+r), fill=255)
    for kind, points in parts:
        if kind == "~":
            points = bend(points)
        at = np.stack([n/2+(points[:, 0]-300)*k, n/2-(points[:, 1]-213)*k], 1)
        if kind and kind in ".*":
            dab(at[0], w*(.72 if kind == "." else 1.35))
            continue
        d.line([tuple(p) for p in at], fill=255, width=max(1, round(w)), joint="curve")
        for p in at if kind == "~" else (at[0], at[-1]):
            dab(p, w*.5)
    return np.asarray(im.resize((n//4, n//4), Image.Resampling.BOX), "f")/255


class Typewriter:
    """Stands in for a font where a form measures its words."""
    def __init__(self, size):
        self.size = size

    def getlength(self, words):
        return .6*self.size*len(words)


def typewrite(sheet, x, y, words, size, color, anchor="lm", bold=False, angle=0., carbon=0.):
    """Strike a line. Each bar has its own fault, each stroke its own force. The
    ribbon is a weave that has been round before. carbon: the copy underneath."""
    rng = np.random.default_rng([sheet.seed, round(x), round(y), len(words)])
    step = .6*size
    long = step*len(words)
    x0 = x-{"l": 0., "m": .5, "r": 1.}[anchor[0]]*long
    edge = round(1.1*size)
    h, w = 2*edge, round(long)+2*edge
    ink = np.zeros((h, w), "f")
    part = x0-math.floor(x0)
    wave = rng.uniform(0, 6.28)
    lean = math.sin(math.radians(angle))
    for i, key in enumerate(words):
        if key == " ":
            continue
        fault = np.random.default_rng([ord(key), 11])
        cast = typebar(key, size, 120 if bold else 86)
        n = cast.shape[0]
        u = edge+part+step*(i+.5)+size*(fault.normal(0, .008)+rng.normal(0, .005))
        v = edge+size*(fault.normal(0, .014)+rng.normal(0, .007))-lean*(step*(i+.5)-long*.5)
        px, py = round(u-n/2), round(v-n/2)
        force = .93+fault.normal(0, .035)+rng.normal(0, .045)+.04*math.sin(wave+i*.23)
        # One side of the slug bites deeper than the other.
        side = np.linspace(-1, 1, n, dtype="f")
        tilt = 1+fault.normal(0, .10)*side[None, :]+fault.normal(0, .13)*side[:, None]
        hit = cast*np.clip(force*tilt, .62, 1.12)
        a, b = max(0, -px), max(0, -py)
        c, d = min(n, w-px), min(n, h-py)
        if c > a and d > b:
            spot = ink[py+b:py+d, px+a:px+c]
            np.maximum(spot, hit[b:d, a:c], out=spot)
    if carbon:
        soft = gaussian_filter(ink, size*(.014+.020*carbon))
        ink = np.clip((soft-.10)*1.30, 0, 1)*(.88+.10*grit(rng, ink.shape, 1.1)+.05*grit(rng, ink.shape, 9.))
        ink += .10*carbon*gaussian_filter(soft, size*.09)
        ink *= .90
    else:
        rough = gaussian_filter(ink, max(.55, size*.012))+.085*grit(rng, ink.shape, .9)*(ink > 0)
        body = np.clip((rough-.34)/.30, 0, 1)
        rows, cols = np.mgrid[0:h, 0:w]
        weave = .5+.25*np.sin((cols+.35*rows)*1.9)+.25*np.sin((rows-.2*cols)*2.1)
        load = .93+.055*grit(rng, ink.shape, 5.)-.13*np.clip(weave-.62, 0, 1)
        load -= .30*np.clip(grit(rng, ink.shape, 1.3)-1.55, 0, 1)
        ink = body*np.clip(load, 0, 1)*np.clip(gaussian_filter(ink, 1.6)*1.35, .66, 1)
    soak(sheet, ink, (math.floor(x0)-edge, round(y)-edge), color)


# ---- The hands -----------------------------------------------------------------

# Alphabet, slant, height and width of the small letters, how much they wander,
# and the pen. The width follows the space the layout leaves for the words.
HANDS = {
    "rowe": dict(form="cursive", slant=.50, tall=.40, wide=1., stray=9, pen="pencil", width=.062),
    "mom": dict(form="cursive", slant=.24, tall=.42, wide=1.05, stray=11, pen="ball", width=.055),
    "parr": dict(form="cursive", slant=.62, tall=.40, wide=1.22, stray=8, pen="nib", width=.062),
    "cole": dict(form="cursive", slant=.10, tall=.38, wide=1.1, stray=22, pen="ball", width=.066),
    "levin": dict(form="cursive", slant=.34, tall=.50, wide=.92, stray=16, pen="ball", width=.055),
    "orders": dict(form="print", slant=.02, tall=.47, wide=1., stray=13, pen="wax", width=.112),
    "foreman": dict(form="print", slant=-.05, tall=.46, wide=1., stray=17, pen="ball", width=.075),
    "lyle": dict(form="print", slant=.12, tall=.40, wide=1.1, stray=8, pen="ball", width=.055, shake=4.),
    "tess": dict(form="print", slant=.30, tall=.44, wide=1.12, stray=20, pen="ball", width=.066),
    "clerk": dict(form="print", slant=.05, tall=.50, wide=.95, stray=12, pen="ball", width=.055),
    "evening": dict(form="print", slant=.12, tall=.46, wide=.92, stray=13, pen="ball", width=.066),
    "glass": dict(form="print", slant=-.10, tall=.45, wide=1., stray=24, pen="ball", width=.062),
    "crew": dict(form="print", slant=.16, tall=.46, wide=1., stray=18, pen="pencil", width=.075),
    "sol": dict(form="print", slant=.22, tall=.42, wide=1.02, stray=13, pen="ball", width=.055),
    "other": dict(form="cursive", slant=.38, tall=.42, wide=1.0, stray=10, pen="ball", width=.055),
}


def draw_line(paths, size, pen, width, rng, pad):
    """Draw strokes with a pen and return the ink on them and its corner."""
    every = np.vstack([p for p, _ in paths])
    low = np.floor(every.min(0)-pad).astype(int)
    high = np.ceil(every.max(0)+pad).astype(int)
    k = 3
    im = Image.new("L", tuple((high-low)*k))
    d = ImageDraw.Draw(im)
    for points, press in paths:
        at = (points-low)*k
        far = np.hypot(*np.diff(at, axis=0).T)
        way = np.concatenate([[0], np.cumsum(far)])
        total = max(way[-1], 1e-3)
        s = np.arange(0, total+1.4, 1.4)
        xy = np.stack([np.interp(s, way, at[:, j]) for j in range(2)], 1)
        # A pen comes down hard and leaves lightly. Pulled strokes are broader.
        t = s/total
        ends = np.minimum(1, .52+s/(k*width*2.4))*np.minimum(1, .42+(total-s)/(k*width*3.2))
        heading = np.gradient(xy[:, 1]) if len(xy) > 2 else np.zeros(len(xy))
        pull = {"ball": .10, "pencil": .20, "wax": .08, "nib": .55}[pen]*np.clip(heading/1.4, -1, 1)
        sway = .06*np.interp(t*len(s)/40., np.arange(400), np.resize(rng.normal(0, 1, 400), 400))
        r = np.maximum(.45*k, .5*k*width*press*ends*(1+pull+sway))
        for (u, v), q in zip(xy, r):
            d.ellipse((u-q, v-q, u+q, v+q), fill=255)
    full = np.asarray(im.resize(tuple(high-low), Image.Resampling.BOX), "f")/255
    shape = full.shape
    if pen == "ball" or pen == "nib":
        # Dye that pooled where the ball turned and skipped where it ran dry.
        ink = full*np.clip(.90+.07*grit(rng, shape, 7.)-.22*np.clip(grit(rng, shape, 1.2)-1.7, 0, 1), 0, 1)
    elif pen == "pencil":
        tooth = .62*grit(rng, shape, .8)+.55*grit(rng, shape, 1.7)
        ink = full*np.clip(.80+.26*tooth+.08*grit(rng, shape, 24.), .16, .98)
    else:
        tooth = .55*grit(rng, shape, 1.)+.70*grit(rng, shape, 2.3)
        ink = full*np.clip(.92+.34*tooth-.22*np.clip(-tooth-.9, 0, 9), .05, 1.)
    return ink, low


def layout(words, form, rng, stray):
    """Strokes of a line in thousandths. Cursive words are one stroke each."""
    table = CURSIVE if form == "cursive" else PRINTED
    x = 0.
    out, extras, word = [], [], []

    def lift():
        if word:
            out.append((bend(np.vstack(word), 7), 1.))
            word.clear()
    for key in words:
        if key == " ":
            lift()
            out.extend(extras)
            extras.clear()
            x += 250+rng.normal(0, 26)
            continue
        key, *above = unicodedata.normalize("NFD", key)
        wide = table[key][0]
        drift = rng.normal(0, stray*.8)
        stretch = 1+rng.normal(0, .035)
        parts = strokes(form, key)
        letter = key.isalpha() and form == "cursive" and table[key] is not PRINTED.get(key)
        if not letter:
            lift()
        for j, (kind, points) in enumerate(parts):
            p = points*(stretch, 1+rng.normal(0, .025))+rng.normal(0, stray*.55, points.shape)+(x, drift)
            if kind == "." and above:
                continue
            if kind == ".":
                q = p[:1]+np.array([[-9, 8], [2, -2], [13, -12]])
                (extras if letter else out).append((q, 2.3))
            elif kind == "=":
                extras.append((p, .92))
            elif letter and kind == "~":
                if key.isupper() and word:
                    lift()
                word.append(p)
            else:
                (out if not letter else extras).append((bend(p, 7) if kind == "~" else p, 1.))
        if above:
            extras.append((np.array([[wide*.46, 398.], [wide*.52, 450.], [wide*.74, 520.]])+(x, drift), 1.1))
        if letter and key in "PTFB":
            lift()
        x += wide*stretch+(0 if letter else 34)
    lift()
    out.extend(extras)
    return out, x


def write(sheet, x, y, words, size, who, color, anchor="mm", angle=0., room=None):
    """One line in somebody's hand. room is the width the words may take."""
    rng = np.random.default_rng([sheet.seed, round(x), round(y), sum(map(ord, words))])
    hand = HANDS[who]
    # The height of a small letter is 300 on every alphabet above.
    k = hand["tall"]*size/300.
    parts, long = layout(words, hand["form"], rng, hand["stray"])
    wide = k*hand["wide"]
    if room:
        wide = np.clip(room/long, wide*.78, wide*1.25)
    total = long*wide
    x0 = x-{"l": 0., "m": .5, "r": 1.}[anchor[0]]*total
    a = math.radians(angle)
    shake = hand.get("shake", 0.)
    slow = np.interp(np.arange(0, 4000), np.arange(0, 4001, 160), rng.normal(0, .035*size, 26))
    paths = []
    for points, press in parts:
        u = points[:, 0]*wide
        v = points[:, 1]*k
        if shake:
            t = np.arange(len(u))
            v = v+shake*.35*np.interp(t, np.arange(0, len(t)+3, 2), rng.normal(0, 1, len(np.arange(0, len(t)+3, 2))))
        v = v+slow[np.clip(u.astype(int), 0, 3999)]
        u = u+hand["slant"]*v
        rise = v-.36*size*(.5 if hand["form"] == "print" else .42)
        px = x0+u*math.cos(a)-0*rise
        py = y-rise-(x0+u-x)*math.sin(a)
        paths.append((np.stack([px, py], 1), press*rng.normal(1, .04)))
    ink, corner = draw_line(paths, size, hand["pen"], hand["width"]*size, rng, round(size*.25)+4)
    soak(sheet, ink, tuple(int(c) for c in corner), color)


def kit(sheet, x, y, words, size, color, anchor, angle, face):
    """Kit writes round and quick with a ballpoint. Break up what a font repeats."""
    rng = np.random.default_rng([sheet.seed, round(x), round(y), 5])
    edge = size
    w, h = round(face.getlength(words))+2*edge, 3*size
    im = Image.new("L", (w, h))
    ImageDraw.Draw(im).text((edge, h/2), words, font=face, fill=255, anchor="lm")
    full = np.asarray(im, "f")/255
    rows, cols = np.mgrid[0:h, 0:w].astype("f")
    amount = size*.030
    rows += amount*grit(rng, full.shape, size*.30)+1.4*amount*grit(rng, full.shape, size*1.1, 1024)
    cols += amount*grit(rng, full.shape, size*.34)
    full = map_coordinates(full, [rows, cols], order=1, mode="constant")
    full *= np.clip(.90+.07*grit(rng, full.shape, 7.)-.22*np.clip(grit(rng, full.shape, 1.2)-1.7, 0, 1), 0, 1)
    ink = Image.fromarray(np.uint8(np.clip(full, 0, 1)*255))
    if angle:
        ink = ink.rotate(angle, Image.Resampling.BICUBIC, expand=True)
    long = w-2*edge
    shift = {"l": .5*long, "m": 0., "r": -.5*long}[anchor[0]]
    cx = x+shift*math.cos(math.radians(angle))
    cy = y-shift*math.sin(math.radians(angle))
    left, top = round(cx-ink.width/2), round(cy-ink.height/2)
    sheet.img.paste(color, (left, top, left+ink.width, top+ink.height), ink)


def loop(sheet, x, y, w, h, color, lean=0., pen="ball", width=6., seed=0):
    """A ring in one quick turn. It starts high on one side, closes late and runs on
    past its own beginning."""
    rng = np.random.default_rng([sheet.seed, round(x), round(y), seed])
    start = rng.uniform(.9, 1.5)
    t = np.linspace(0, 1, 90)
    turn = start+t*(2*math.pi+rng.uniform(.55, .95))
    grow = 1+.13*(t-.45)+.045*np.sin(2*turn+rng.uniform(0, 6))+.03*np.sin(3*turn+rng.uniform(0, 6))
    # The pen is already moving when it lands and still moving when it leaves.
    grow = grow+.22*np.clip(1-t/.07, 0, 1)**2+.24*np.clip((t-.93)/.07, 0, 1)**1.6
    u = w*np.cos(turn)*grow
    v = h*np.sin(turn)*grow*(1+rng.normal(0, .03))
    points = np.stack([x+u+v*(lean+.10), y-v+u*lean], 1)
    ink, corner = draw_line([(points, 1.)], 90, pen, width, rng, 30)
    soak(sheet, ink, tuple(int(c) for c in corner), color)


def drag(sheet, points, color, pen="wax", width=11., press=1.):
    """One stroke of a pen through these places."""
    rng = np.random.default_rng([sheet.seed, round(points[0][0]), round(points[0][1])])
    path = bend(np.array(points, float), 14)
    path = path+np.stack([np.interp(np.arange(len(path)), np.arange(0, len(path)+9, 8),
                                    rng.normal(0, width*.16, len(np.arange(0, len(path)+9, 8)))) for _ in range(2)], 1)
    ink, corner = draw_line([(path, press)], 90, pen, width, rng, 30)
    soak(sheet, ink, tuple(int(c) for c in corner), color)


def press(sheet, die, place, angle, color):
    """A rubber stamp, rocked down by hand. The pad was dry in patches, the rim of
    the rubber prints heaviest and one side hardly touched."""
    rng = np.random.default_rng([sheet.seed, die.width, round(place[0])])
    pad = 14
    big = Image.new("L", (die.width+2*pad, die.height+2*pad))
    big.paste(die, (pad, pad))
    cut = np.asarray(big, "f")/255
    h, w = cut.shape
    edge = np.clip(cut-gaussian_filter(cut, 4.5)*.80, 0, 1)
    tilt = 1+.26*np.linspace(-1, 1, w)[None]*rng.choice([-1, 1])+.16*np.linspace(-1, 1, h)[:, None]*rng.choice([-1, 1])
    load = .56+.55*edge+.20*grit(rng, cut.shape, 22.)+.13*grit(rng, cut.shape, 5.)
    ink = gaussian_filter(cut, .9)*np.clip(load*tilt, .34, .96)
    ink *= 1-.62*np.clip(grit(rng, cut.shape, 1.5)-1.15, 0, 1)
    # A second, fainter touch as it was lifted.
    ink = np.maximum(ink, .15*np.roll(np.roll(ink, 3, 0), -5, 1))
    im = Image.fromarray(np.uint8(np.clip(ink, 0, 1)*255)).rotate(angle, Image.Resampling.BICUBIC, expand=True)
    x, y = round(place[0]-im.width/2), round(place[1]-im.height/2)
    sheet.img.paste(color, (x, y, x+im.width, y+im.height), im)
