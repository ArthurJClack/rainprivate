# Cell merging

`bake/cell_merge.gd` turns everything in a cell into a few meshes. `add()` merges a mesh into its material and class; `copy()` counts
repeats, and six or more of one kind become a MultiMesh. `commit()` returns plain arrays, `mesh_of()` makes the Mesh, on any thread.

- Classes set how far a part is drawn (`REACH`): ground and buildings far, props near.
- A dense cell has to stay under 40 draw calls. The test cell of 2,000 props takes 9.
- Things that move, break or get picked up don't go in here: they are entities.

`merge_test` compares pictures of the merged and loose cell. It needs a window, or xvfb on a server.
