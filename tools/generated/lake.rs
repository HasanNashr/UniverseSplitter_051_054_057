// Contoh hasil tools/genmap.py --template lake --seed 42 --w 15 --h 10
// File contoh: tempel literal MapDef di bawah ini ke
// `pub static MAPS: &[MapDef]` di world.rs.
pub static MAPS: &[MapDef] = &[
MapDef {
    name: "Lake s42",
    grid: &[
        // template=lake seed=42 w=15 h=10
        &[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        &[1, 0, 0, 0, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 1],
        &[1, 0, 0, 5, 5, 6, 6, 6, 6, 6, 5, 5, 2, 2, 1],
        &[1, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 5, 0, 0, 1],
        &[1, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 5, 0, 0, 1],
        &[1, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 5, 0, 0, 1],
        &[1, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 5, 0, 0, 1],
        &[1, 0, 0, 5, 5, 6, 6, 6, 6, 6, 5, 5, 0, 0, 1],
        &[1, 2, 2, 2, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 1],
        &[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
    ],
    w: 15,
    h: 10,
    spawn: (56.0, 88.0),
    npcs: &[],
    trainers: &[],
    portals: &[],
    signs: &[],
    chests: &[],
    crates: &[],
    plates: &[],
    gates: &[],
    enemies: &[],
},
];
