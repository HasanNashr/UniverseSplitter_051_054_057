// Contoh hasil tools/genmap.py --template forest --seed 42 --w 15 --h 10
// File contoh: tempel literal MapDef di bawah ini ke
// `pub static MAPS: &[MapDef]` di world.rs.
pub static MAPS: &[MapDef] = &[
MapDef {
    name: "Forest s42",
    grid: &[
        // template=forest seed=42 w=15 h=10
        &[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        &[1, 4, 4, 4, 4, 0, 4, 0, 4, 4, 4, 4, 4, 4, 1],
        &[1, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 1],
        &[1, 4, 4, 0, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
        &[1, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 4, 5, 1],
        &[1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
        &[1, 0, 4, 4, 5, 5, 4, 5, 0, 4, 5, 5, 5, 4, 1],
        &[1, 4, 4, 4, 4, 5, 5, 5, 4, 0, 4, 4, 4, 4, 1],
        &[1, 4, 0, 4, 4, 4, 0, 4, 0, 0, 4, 0, 4, 4, 1],
        &[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
    ],
    w: 15,
    h: 10,
    spawn: (120.0, 72.0),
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
