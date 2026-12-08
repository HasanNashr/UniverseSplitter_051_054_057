// Contoh hasil tools/genmap.py --template grassland --seed 42 --w 15 --h 10
// File contoh: tempel literal MapDef di bawah ini ke
// `pub static MAPS: &[MapDef]` di world.rs.
pub static MAPS: &[MapDef] = &[
MapDef {
    name: "Grassland s42",
    grid: &[
        // template=grassland seed=42 w=15 h=10
        &[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        &[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
        &[1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1],
        &[1, 1, 0, 0, 1, 0, 1, 0, 0, 7, 7, 0, 1, 1, 1],
        &[1, 0, 0, 0, 0, 0, 0, 5, 5, 7, 7, 0, 0, 0, 1],
        &[1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 5, 1],
        &[1, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 5, 1],
        &[1, 0, 5, 5, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1],
        &[1, 0, 0, 5, 5, 5, 0, 0, 0, 0, 0, 0, 0, 0, 1],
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
