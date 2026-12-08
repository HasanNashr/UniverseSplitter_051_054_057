"""Karakter Vector Valley HD: pemain dan NPC.

Setiap bagian digambar sebagai grid teks: satu karakter = satu warna palet.
vvlib menyusun bagian menjadi frame 32x32, memecahnya ke lapisan Aseprite,
dan mencerminkan arah kanan dari arah kiri.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vvlib as V

# Legenda global: huruf -> nama warna di palet.
V.legend(
    {
        "o": "ink", "O": "ink_soft",
        "h": "hair", "H": "hair_h", "q": "hair_s",
        "s": "skin", "S": "skin_s", "K": "skin_h",
        "b": "blue", "B": "blue_s", "N": "blue_h", "D": "blue_d",
        "r": "red", "R": "red_s", "E": "red_h",
        "g": "gold", "G": "gold_s", "u": "buckle",
        "p": "slate", "P": "slate_s", "l": "slate_h",
        "t": "boot", "T": "boot_s",
        "w": "ivory", "W": "ivory_s", "v": "ivory_h",
        "e": "eye", "i": "eye_h", "m": "mouth",
        "n": "moss", "N2": "moss", "c": "crys", "C": "crys_s",
        "y": "yellow", "Y": "yellow_h", "x": "orange", "X": "orange_s",
        "k": "pink", "K2": "pink_s", "a": "teal", "A": "teal_s",
        "d": "wood", "D2": "wood_s", "f": "wood_h",
        "z": "stone", "Z": "stone_s", "j": "stone_d",
        "q2": "hair_s",
    }
)

# ---------------------------------------------------------------- pemain


def player():
    parts = {}

    # ---- kepala menghadap bawah (14x12) di (9,3)
    parts["head_dn"] = [
        "..oooooooooo..",
        "ohhhhhhhhhhhho",
        "ohHHhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhsssssssshho",
        "ohssssssssssho",
        "osssesssssesso",
        "osssesssssesso",
        "ossssssSSsssso",
        "osssssssssssso",
        "..osssssssso..",
        ".....osso.....",
    ]
    parts["head_dn_blink"] = list(parts["head_dn"])
    parts["head_dn_blink"][6] = "osssSsssssSsso"
    parts["head_dn_blink"][7] = "osssssssssssso"

    # ---- kepala menghadap atas (belakang kepala, 14x12)
    parts["head_up"] = [
        "..oooooooooo..",
        "ohhhhhhhhhhhho",
        "ohhHHhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "oqhhhhhhhhhhqo",
        ".ohhhhhhhhhho.",
        ".....osso.....",
    ]

    # ---- kepala menghadap kiri (profil, 14x12)
    parts["head_lt"] = [
        "..oooooooooo..",
        "ohhhhhhhhhhhho",
        "ohHHhhhhhhhhho",
        "ohhhhhhhhhhhho",
        "ohhsssssssshho",
        "ohssssssssssho",
        "oseessssssssso",
        "ohssssssssssso",
        "ohsssssSssssso",
        ".osssssssssso.",
        "..osssssssso..",
        ".....osso.....",
    ]

    # ---- torso bawah (12x11) di (10,14)
    parts["torso_dn"] = [
        "..oooooooo..",
        ".orrrrrrrro.",
        ".orrrrrrrro.",
        "obrrrrrrrrbo",
        "obbrrrrrrbbo",
        "obbbbbbbbbbo",
        "oNbNbbbbNbNo",
        "oBggggggggBo",
        "oBguuuuuugBo",
        "oppppppppppo",
        "oppppppppppo",
    ]

    # ---- torso atas (belakang)
    parts["torso_up"] = [
        "..oooooooo..",
        ".orrrrrrrro.",
        ".orrrrrrrro.",
        "obrrrrrrrrbo",
        "obbrrrrrrbbo",
        "obbbbbbbbbbo",
        "oNbNbbbbNbNo",
        "oBggggggggBo",
        "oBggggggggBo",
        "oppppppppppo",
        "oppppppppppo",
    ]

    # ---- torso kiri (profil)
    parts["torso_lt"] = [
        "..oooooooo..",
        ".orrrrrrrro.",
        ".orrrrrrrro.",
        "obrrrrrrrrbo",
        "obbrrrrrrbbo",
        "obbbbbbbbbbo",
        "oNbbbbbbbNbo",
        "oBggggggggBo",
        "oBguuuugggBo",
        "oppppppppppo",
        "oppppppppppo",
    ]

    # ---- kaki bawah (10x6) di (11,24)
    parts["legs_dn_a"] = [
        "oppo..oppo",
        "oppo..oppo",
        "oppo..oppo",
        "otTo..otTo",
        "ottt..ottt",
        "oTTo..oTTo",
    ]
    parts["legs_dn_b"] = [
        "oppo..oppo",
        "oppo..oppo",
        "oPpo..oppo",
        "otTo..otTo",
        "ottt..oTTo",
        "oTTo......",
    ]
    parts["legs_dn_c"] = [
        "oppo..oppo",
        "oppo..oppo",
        "oppo..oPpo",
        "otTo..otTo",
        "oTTo..ottt",
        "......oTTo",
    ]

    # ---- kaki atas (10x6)
    parts["legs_up_a"] = [
        "oppo..oppo",
        "oppo..oppo",
        "oppo..oppo",
        "otTo..otTo",
        "ottt..ottt",
        "oTTo..oTTo",
    ]
    parts["legs_up_b"] = [
        "oppo..oppo",
        "oppo..oppo",
        "oPpo..oppo",
        "otTo..otTo",
        "ottt..oTTo",
        "oTTo......",
    ]

    # ---- kaki kiri (profil, 10x6)
    parts["legs_lt_a"] = [
        "..oppppo..",
        "..oppppo..",
        "..oppppo..",
        "..otTtto..",
        "..otttto..",
        "..oTTTTo..",
    ]
    parts["legs_lt_b"] = [
        "..oppppo..",
        "..oppppo..",
        ".oppo.ppo.",
        ".otTo.otTo",
        ".ottt.oTTo",
        ".oTTo.....",
    ]
    parts["legs_lt_c"] = [
        "..oppppo..",
        "..oppppo..",
        "..oppo.ppo",
        "..otTo.oto",
        "..oTTo.ott",
        ".......oTt",
    ]

    def build(head, torso, legs, dy=0, ldy=0, flip=False, hx=9, tx=10, lx=11):
        return V.compose(
            parts,
            [(torso, tx, 14 + dy), (legs, lx, 24 + ldy), (head, hx, 3 + dy)],
            flip=flip,
        )

    IDLE, WALK = 4, 8
    anims = [
        {"tag": "idle_down", "fps": IDLE, "loop": True, "frames": [
            build("head_dn", "torso_dn", "legs_dn_a"),
            build("head_dn_blink", "torso_dn", "legs_dn_a", dy=1),
        ]},
        {"tag": "walk_down", "fps": WALK, "loop": True, "frames": [
            build("head_dn", "torso_dn", "legs_dn_a"),
            build("head_dn", "torso_dn", "legs_dn_b", ldy=-1),
            build("head_dn", "torso_dn", "legs_dn_a", dy=1),
            build("head_dn", "torso_dn", "legs_dn_c", ldy=-1),
        ]},
        {"tag": "idle_up", "fps": IDLE, "loop": True, "frames": [
            build("head_up", "torso_up", "legs_up_a"),
            build("head_up", "torso_up", "legs_up_a", dy=1),
        ]},
        {"tag": "walk_up", "fps": WALK, "loop": True, "frames": [
            build("head_up", "torso_up", "legs_up_a"),
            build("head_up", "torso_up", "legs_up_b", ldy=-1),
            build("head_up", "torso_up", "legs_up_a", dy=1),
            build("head_up", "torso_up", "legs_up_b", ldy=-1),
        ]},
        {"tag": "idle_left", "fps": IDLE, "loop": True, "frames": [
            build("head_lt", "torso_lt", "legs_lt_a"),
            build("head_lt", "torso_lt", "legs_lt_a", dy=1),
        ]},
        {"tag": "walk_left", "fps": WALK, "loop": True, "frames": [
            build("head_lt", "torso_lt", "legs_lt_a"),
            build("head_lt", "torso_lt", "legs_lt_b", ldy=-1),
            build("head_lt", "torso_lt", "legs_lt_a", dy=1),
            build("head_lt", "torso_lt", "legs_lt_c", ldy=-1),
        ]},
    ]

    # arah kanan = cermin arah kiri
    for a in list(anims):
        if a["tag"].endswith("_left"):
            anims.append({
                "tag": a["tag"].replace("_left", "_right"),
                "fps": a["fps"],
                "loop": True,
                "frames": [[row[::-1] for row in fr] for fr in a["frames"]],
            })

    return V.write_animset(
        "asset_pack/build/characters",
        "player_overworld",
        anims,
        "asset_pack/characters/player/player_overworld.aseprite",
    )


def _npc(name, parts, folder, hx=9, tx=10, lx=11, hy=3, ty=14, ly=24):
    """Rangkaian animasi NPC standar dari satu set bagian tubuh."""
    V.lint_parts(parts)

    def build(head, torso, legs, dy=0, ldy=0, flip=False):
        return V.compose(
            parts,
            [(torso, tx, ty + dy), (legs, lx, ly + ldy), (head, hx, hy + dy)],
            flip=flip,
        )

    anims = [
        {"tag": "idle_down", "fps": 4, "loop": True, "frames": [
            build("head_dn", "torso_dn", "legs_dn_a"),
            build("head_dn", "torso_dn", "legs_dn_a", dy=1),
        ]},
        {"tag": "walk_down", "fps": 8, "loop": True, "frames": [
            build("head_dn", "torso_dn", "legs_dn_a"),
            build("head_dn", "torso_dn", "legs_dn_b", ldy=-1),
            build("head_dn", "torso_dn", "legs_dn_a", dy=1),
            build("head_dn", "torso_dn", "legs_dn_c", ldy=-1),
        ]},
        {"tag": "idle_up", "fps": 4, "loop": True, "frames": [
            build("head_up", "torso_up", "legs_up_a"),
            build("head_up", "torso_up", "legs_up_a", dy=1),
        ]},
        {"tag": "walk_up", "fps": 8, "loop": True, "frames": [
            build("head_up", "torso_up", "legs_up_a"),
            build("head_up", "torso_up", "legs_up_b", ldy=-1),
            build("head_up", "torso_up", "legs_up_a", dy=1),
            build("head_up", "torso_up", "legs_up_b", ldy=-1),
        ]},
        {"tag": "idle_left", "fps": 4, "loop": True, "frames": [
            build("head_lt", "torso_lt", "legs_lt_a"),
            build("head_lt", "torso_lt", "legs_lt_a", dy=1),
        ]},
        {"tag": "walk_left", "fps": 8, "loop": True, "frames": [
            build("head_lt", "torso_lt", "legs_lt_a"),
            build("head_lt", "torso_lt", "legs_lt_b", ldy=-1),
            build("head_lt", "torso_lt", "legs_lt_a", dy=1),
            build("head_lt", "torso_lt", "legs_lt_c", ldy=-1),
        ]},
    ]
    for a in list(anims):
        if a["tag"].endswith("_left"):
            anims.append({
                "tag": a["tag"].replace("_left", "_right"),
                "fps": a["fps"],
                "loop": True,
                "frames": [[row[::-1] for row in fr] for fr in a["frames"]],
            })
    return V.write_animset(
        "asset_pack/build/characters",
        name,
        anims,
        "asset_pack/characters/npcs/%s/%s.aseprite" % (folder, name),
    )


def npc_elder():
    p = {}
    # kepala botak berjanggut putih
    p["head_dn"] = [
        "..oooooooooo..",
        "osssssssssssso",
        "osKssssssssKso",
        "osssssssssssso",
        "ossesssssessso",
        "osssssssssssso",
        "owwwwwwwwwwwwo",
        "owwwwwWWwwwwwo",
        "owwwwwwwwwwwwo",
        ".owwwwwwwwwwo.",
        "..owwwwwwwwo..",
        "....owwwo.....",
    ]
    p["head_up"] = [
        "..oooooooooo..",
        "osssssssssssso",
        "osKssssssssKso",
        "osssssssssssso",
        "osssssssssssso",
        "osssssssssssso",
        "osssssssssssso",
        "owwwwwwwwwwwwo",
        "owwwwwwwwwwwwo",
        ".owwwwwwwwwwo.",
        "..owwwwwwwwo..",
        "....owwwo.....",
    ]
    p["head_lt"] = [
        "..oooooooooo..",
        "osssssssssssso",
        "osKssssssssKso",
        "osssssssssssso",
        "ossessssssssso",
        "osssssssssssso",
        "owwwwwwwwwwwwo",
        "owwwwwwwwwwwwo",
        "owwwwwwWWwwwwo",
        ".owwwwwwwwwwo.",
        "..owwwwwwwwo..",
        "....owwwo.....",
    ]
    p["torso_dn"] = [
        "..oooooooo..",
        ".owwwwwwwwo.",
        ".owWWwwWWwo.",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
        "oWwwwwwwwwWo",
        "oggggggggggo",
        "oggGggggGggo",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
    ]
    p["torso_up"] = p["torso_dn"]
    p["torso_lt"] = [
        "..oooooooo..",
        ".owwwwwwwwo.",
        ".owWWwwWWwo.",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
        "oWwwwwwwwwWo",
        "oggggggggggo",
        "oggggggggggo",
        "owwwwwwwwwwo",
        "owwwwwwwwwwo",
    ]
    # jubah bawah (lebar) + kaki mengintip
    robe_a = [
        "..owwwwwwwo...",
        ".owwwwwwwwwo..",
        "owwwwwwwwwwwo.",
        "owwwwwwwwwwwo.",
        "oggggggggggggo",
        ".otto..otto...",
    ]
    robe_b = [
        "..owwwwwwwo...",
        ".owwwwwwwwwo..",
        "owwwwwwwwwwwo.",
        "owwwwwwwwwwwo.",
        "oggggggggggggo",
        "..otto.otto...",
    ]
    p["legs_dn_a"] = robe_a
    p["legs_dn_b"] = robe_b
    p["legs_dn_c"] = robe_a
    p["legs_up_a"] = robe_a
    p["legs_up_b"] = robe_b
    p["legs_lt_a"] = robe_a
    p["legs_lt_b"] = robe_b
    p["legs_lt_c"] = robe_a
    return _npc("npc_elder", p, "elder")


def npc_merchant():
    p = {}
    p["head_dn"] = [
        "..oooooooooo..",
        "oyyyyyyyyyyyyo",
        "oyYYyyyyyyYYyo",
        "osssssssssssso",
        "ossesssssessso",
        "osssssssssssso",
        "osssssSSssssso",
        ".ossssssssso..",
        "..ossssssso...",
        "....osso......",
        "..............",
        "..............",
    ]
    p["head_up"] = [
        "..oooooooooo..",
        "oyyyyyyyyyyyyo",
        "oyYYyyyyyyYYyo",
        "oyyyyyyyyyyyyo",
        "oyyyyyyyyyyyyo",
        "oyyyyyyyyyyyyo",
        "oyyyyyyyyyyyyo",
        ".oyyyyyyyyyyo.",
        "..oyyyyyyyyo..",
        "....oyyyo.....",
        "..............",
        "..............",
    ]
    p["head_lt"] = [
        "..oooooooooo..",
        "oyyyyyyyyyyyyo",
        "oyYYyyyyyyYYyo",
        "osssssssssssso",
        "osseesssssssoo",
        "osssssssssssso",
        "osssssSSssssso",
        ".ossssssssso..",
        "..ossssssso...",
        "....osso......",
        "..............",
        "..............",
    ]
    p["torso_dn"] = [
        "..oooooooo..",
        ".oaaaaaaaao.",
        ".oaaaaaaaao.",
        "oawwwwwwwwao",
        "oawwwwwwwwao",
        "oawwwwwwwwao",
        "oaWwwwwwwWao",
        "oayyyyyyyyao",
        "oayyYyyYyyao",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
    ]
    p["torso_up"] = [
        "..oooooooo..",
        ".oaaaaaaaaao",
        ".oaaaaaaaaao",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
        "oaAaaaaaaAao",
        "oayyyyyyyyao",
        "oayyyyyyyyao",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
    ]
    p["torso_lt"] = p["torso_up"]
    skirt_a = [
        "..oaaaaaao..",
        "..oaaaaaao..",
        ".oaaaaaaaao.",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
        ".otto..otto.",
    ]
    skirt_b = [
        "..oaaaaaao..",
        "..oaaaaaao..",
        ".oaaaaaaaao.",
        "oaaaaaaaaaao",
        "oaaaaaaaaaao",
        "..otto.otto.",
    ]
    p["legs_dn_a"] = skirt_a
    p["legs_dn_b"] = skirt_b
    p["legs_dn_c"] = skirt_a
    p["legs_up_a"] = skirt_a
    p["legs_up_b"] = skirt_b
    p["legs_lt_a"] = skirt_a
    p["legs_lt_b"] = skirt_b
    p["legs_lt_c"] = skirt_a
    return _npc("npc_merchant", p, "merchant")


def npc_guard():
    p = {}
    p["head_dn"] = [
        "..oooooooooo..",
        "...orrrrrro...",
        "..ozzzzzzzzo..",
        ".ozzzzzzzzzzo.",
        ".ozzzzzzzzzzo.",
        "ozzzzzzzzzzzzo",
        "osssssssssssso",
        "ossesssssessso",
        "osssssssssssso",
        ".ossssssssso..",
        "..ossssssso...",
        "....osso......",
    ]
    p["head_up"] = [
        "..oooooooooo..",
        "...orrrrrro...",
        "..ozzzzzzzzo..",
        ".ozzzzzzzzzzo.",
        ".ozzzzzzzzzzo.",
        "ozzzzzzzzzzzzo",
        "ozzzzzzzzzzzzo",
        "ozzzzzzzzzzzzo",
        "ozZzzzzzzzZzzo",
        ".ozzzzzzzzzo..",
        "..ozzzzzzzo...",
        "....osso......",
    ]
    p["head_lt"] = [
        "..oooooooooo..",
        "...orrrrrro...",
        "..ozzzzzzzzo..",
        ".ozzzzzzzzzzo.",
        ".ozzzzzzzzzzo.",
        "ozzzzzzzzzzzzo",
        "osssssssssssso",
        "osseesssssssso",
        "osssssssssssso",
        ".ossssssssso..",
        "..ossssssso...",
        "....osso......",
    ]
    p["torso_dn"] = [
        "..oooooooo..",
        ".ozzzzzzzzo.",
        "ozzzzzzzzzzo",
        "oZzzzzzzzzZo",
        "oszzzzzzzzso",
        "oszzzzzzzzso",
        "ozzzzzzzzzzo",
        "oggggggggggo",
        "oguGggggGuGo",
        "ozzzzzzzzzzo",
        "ozzzzzzzzzzo",
    ]
    p["torso_up"] = [
        "..oooooooo..",
        ".ozzzzzzzzo.",
        "ozzzzzzzzzzo",
        "oZzzzzzzzzZo",
        "oszzzzzzzzso",
        "oszzzzzzzzso",
        "ozzzzzzzzzzo",
        "oggggggggggo",
        "oggggggggggo",
        "ozzzzzzzzzzo",
        "ozzzzzzzzzzo",
    ]
    p["torso_lt"] = [
        "..oooooooo..",
        ".ozzzzzzzzo.",
        "ozzzzzzzzzzo",
        "oZzzzzzzzzZo",
        "oszzzzzzzzso",
        "oszzzzzzzzso",
        "ozzzzzzzzzzo",
        "oggggggggggo",
        "oggggggGuGGo",
        "ozzzzzzzzzzo",
        "ozzzzzzzzzzo",
    ]
    legs_a = [
        "ozzzo..ozzo",
        "ozzzo..ozzo",
        "ozzzo..ozzo",
        "otto...otto",
        "ottto..otto",
        "oTTo...oTTo",
    ]
    legs_b = [
        "ozzzo..ozzo",
        "ozzzo..ozzo",
        "ozZo...ozzo",
        "otto...otto",
        "ottto..oTTo",
        "oTTo.......",
    ]
    legs_c = [
        "ozzzo..ozzo",
        "ozzzo..ozzo",
        "ozzo...ozZo",
        "otto...otto",
        "oTTo...otto",
        ".......oTTo",
    ]
    for k in ("dn", "up"):
        p["legs_%s_a" % k] = legs_a
        p["legs_%s_b" % k] = legs_b
    p["legs_dn_c"] = legs_c
    p["legs_lt_a"] = [
        "..ozzzo...",
        "..ozzzo...",
        "..ozzzo...",
        "..otto....",
        "..ottto...",
        "..oTTo....",
    ]
    p["legs_lt_b"] = [
        "..ozzzo...",
        "..ozzzo...",
        ".ozzo.otto",
        ".otto.ottt",
        ".oTTo..oTT",
        "..........",
    ]
    p["legs_lt_c"] = [
        "..ozzzo...",
        "..ozzzo...",
        "..ozzo.ozo",
        "..otto.ott",
        "..oTTo.ott",
        ".......oTt",
    ]
    return _npc("npc_guard", p, "guard")


def npc_kid():
    p = {}
    p["head_dn"] = [
        "..oooooooo..",
        ".ohhhhhhhho.",
        ".ohHHhhhhho.",
        ".ohhhhhhhho.",
        ".ohssssssho.",
        ".osssesssso.",
        ".osssesssso.",
        ".ossssSSsso.",
        "..osssssso..",
        "...osso.....",
    ]
    p["head_up"] = [
        "..oooooooo..",
        ".ohhhhhhhho.",
        ".ohHHhhhhho.",
        ".ohhhhhhhho.",
        ".ohhhhhhhho.",
        ".ohhhhhhhho.",
        ".ohhhhhhhho.",
        ".oqhhhhhhqo.",
        "..ohhhhhho..",
        "...osso.....",
    ]
    p["head_lt"] = [
        "..oooooooo..",
        ".ohhhhhhhho.",
        ".ohHHhhhhho.",
        ".ohhhhhhhho.",
        ".ohssssssho.",
        ".oseesssso..",
        ".ohsssssso..",
        ".ohssSssso..",
        "..osssssso..",
        "...osso.....",
    ]
    p["torso_dn"] = [
        "..oooooo..",
        ".oaaaaaao.",
        ".oaaaaaao.",
        "oawwwwwwao",
        "oawwwwwwao",
        "oaaaaaaaao",
        "oayyyyyyao",
        "oaaaaaaaao",
    ]
    p["torso_up"] = [
        "..oooooo..",
        ".oaaaaaao.",
        ".oaaaaaao.",
        "oaaaaaaaao",
        "oaaaaaaaao",
        "oaaaaaaaao",
        "oayyyyyyao",
        "oaaaaaaaao",
    ]
    p["torso_lt"] = p["torso_up"]
    legs_a = [
        "oaaao.aaao",
        "oaaao.aaao",
        "otto..otto",
        "oTTo..oTTo",
    ]
    legs_b = [
        "oaaao.aaao",
        "oaAao.aaao",
        "otto..oTTo",
        "oTTo......",
    ]
    legs_c = [
        "oaaao.aaao",
        "oaaao.oAao",
        "oTTo..otto",
        "......oTTo",
    ]
    for k in ("dn", "up"):
        p["legs_%s_a" % k] = legs_a
        p["legs_%s_b" % k] = legs_b
    p["legs_dn_c"] = legs_c
    p["legs_lt_a"] = [
        "..oaaao...",
        "..oaaao...",
        "..otto....",
        "..oTTo....",
    ]
    p["legs_lt_b"] = [
        "..oaaao...",
        ".oaaao.oto",
        ".otto.otto",
        ".oTTo..oTT",
    ]
    p["legs_lt_c"] = [
        "..oaaao...",
        "..oaAao...",
        "..oTTo....",
        "..ottto...",
    ]
    return _npc("npc_kid", p, "resident", hx=10, tx=11, lx=12, hy=6, ty=15, ly=23)


if __name__ == "__main__":
    player()
    npc_elder()
    npc_merchant()
    npc_guard()
    npc_kid()
