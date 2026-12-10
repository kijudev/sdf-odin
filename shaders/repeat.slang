import noise;
import primitive;
import uniforms;

/*
    Limited repetition - one edit drawn as a grid of `rep_count` copies,
    centered on the edit. We never loop over all the copies. Instead we
    find which cell of the grid the local point `q` is in, and only
    look at the copies nearby.

    Each copy can be randomly scaled, moved around its cell, or left
    out, but it always stays inside its own cell (the CPU pushes the
    spacing apart to make sure). So the nearest copy is either in the
    2x2x2 block of cells closest to `q`, or further away than the walls
    of that block. That's up to 8 evaluations, but the cheap box bound
    skips most of them.

    Why not just the one cell `q` is in? That only works when every
    copy is the same and centered in its cell - then the copy in our
    cell is always the nearest. Once copies differ, a copy next door
    can reach closer than ours, and an empty cell has nothing at all.
*/

// A copy of the edit. `q` is the point in the copy's own space and `scale` its size.
struct Copy
{
    float3 q;
    float scale;
};

/*
    Where `q` is in the grid:

        index  - the cell it's in, 0 to count - 1 on each axis.
        cell   - `q` relative to that cell's center.
        toward - which neighbor is nearer on each axis, -1 or +1.
                 The 2x2x2 block is our cell plus those neighbors.

    Outside the grid `round` would pick a cell that isn't there, so the
    index is clamped to the outermost one.
*/
struct Grid
{
    float3 index;
    float3 cell;
    float3 toward;
};

bool repeated(Edit_Gpu e)
{
    return any(e.rep_count > 1);
}

Grid grid_at(float3 q, Edit_Gpu e)
{
    float3 last = float3(e.rep_count) - 1.0;

    Grid g;
    g.index = clamp(round(q / max(e.rep_spacing, 1e-6) + last * 0.5), 0.0, last);
    g.cell = q - e.rep_spacing * (g.index - last * 0.5);
    g.toward = select(g.cell < 0.0, -1.0, 1.0);
    return g;
}

/*
    The copy in the `i`th cell of the 2x2x2 block, 0 is our own cell.
    The bits of `i` say which axes step over to the neighbor. False
    when that cell is outside the grid, or its copy was left out.

    Everything random about a copy comes from hashing its cell index,
    so a copy is the same no matter which point asks about it:

        keep   - copies whose number is above the density are left out.
                 With `rep_clump` the number comes from smooth noise
                 over the cells instead, so neighbors are left out
                 together and we get clumps and clearings.
        scale  - 1 ± `rep_jitter`.
        offset - a random move within the room the copy has left in
                 its cell. Only along repeated axes - on a single cell
                 axis there are no neighbors to stay away from, so the
                 copy would just leave the grid's plane.

    Scaling a copy is done by scaling the point the other way, and
    multiplying the distance back by the scale afterwards.
*/
bool repeat_copy(Grid g, Edit_Gpu e, uint i, out Copy c)
{
    c = { g.cell, 1.0 };

    float3 step = float3(i & 1, (i >> 1) & 1, (i >> 2) & 1) * g.toward;
    float3 index = g.index + step;
    if (any(index < 0.0 || index > float3(e.rep_count) - 1.0))
        return false;

    int3 cell = int3(index);
    uint seed = e.seed + SEED_REPEAT;

    float keep = e.rep_clump > 0.0 ? value_noise(index * e.rep_clump, seed) : hash(cell, seed);
    if (keep > e.rep_density)
        return false;

    c.scale = 1.0 + e.rep_jitter * (hash(cell, seed + 1) * 2.0 - 1.0);

    float3 r = float3(hash(cell, seed + 2), hash(cell, seed + 3), hash(cell, seed + 4)) * 2.0 - 1.0;
    float3 room = max(e.rep_spacing * 0.5 - e.bound_half * c.scale, 0.0);
    float3 offset = select(e.rep_count > 1, r * room * e.rep_offset, 0.0);

    c.q = (g.cell - e.rep_spacing * step - offset) / c.scale;
    return true;
}

/*
    How far `q` is from any cell outside its 2x2x2 block - no copy out
    there can be closer than this. On each axis the block spans our
    cell and the neighbor `toward` us, so in cell units:

        the wall behind us is  half a cell + |cell|  away
        the wall beyond is   1.5 cells - |cell|  away

    A wall only counts when there are cells behind it. This never gets
    below half a cell, so rays crossing empty cells take big steps and
    never get stuck at a wall.
*/
float repeat_floor(Grid g, Edit_Gpu e)
{
    float3 last = float3(e.rep_count) - 1.0;
    float3 half_cell = e.rep_spacing * 0.5;

    float d = 1e10;
    for (uint k = 0; k < 3; k++)
    {
        float l = abs(g.cell[k]);
        float behind = g.index[k] - g.toward[k];
        float beyond = g.index[k] + 2.0 * g.toward[k];

        if (behind >= 0.0 && behind <= last[k])
            d = min(d, half_cell[k] + l);
        if (beyond >= 0.0 && beyond <= last[k])
            d = min(d, 3.0 * half_cell[k] - l);
    }
    return d;
}

// The distance to the copy's bounding box. Never more than the distance to the copy, and cheap.
float copy_bound(Copy c, Edit_Gpu e)
{
    return sdf_box(c.q, e.bound_half) * c.scale;
}

// The copy whose box is nearest to `q`, for things that only need one copy, like colors.
Copy nearest_copy(float3 q, Edit_Gpu e)
{
    Copy best = { q, 1.0 };
    if (!repeated(e))
        return best;

    Grid g = grid_at(q, e);
    float d = 1e10;
    for (uint i = 0; i < 8; i++)
    {
        Copy c;
        if (!repeat_copy(g, e, i, c))
            continue;

        float b = copy_bound(c, e);
        if (b < d)
        {
            d = b;
            best = c;
        }
    }
    return best;
}
