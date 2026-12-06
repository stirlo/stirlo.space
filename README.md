# stirlo.space
simple html-css/js code for a star field
add WebFinger ASAP

## Voyage

Choose Voyage on the homepage for a seeded ambient route through twelve types
of sectors. Cruise controls the pace. Quality selects the render tier. The
ship log keeps the latest 50 discoveries on the device. Hide controls leaves
the voyage running, and End voyage returns to the original click-to-jump mode.

`?voyage=1` opens the voyage. `?q=low|medium|high|ultra` selects a tier and
`?hdr=0|1` selects the requested output range. The catalog normally uses
JavaScript. Add `&wasm=1` to test its SIMD equivalent or `&wasm=bench` to show
the catalog microbenchmark on the device. Compile the binary from its source
with `wat2wasm visual/sectors.wat -o visual/sectors.wasm`.
