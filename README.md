# BUI for OCaml 5

Build a user interface with BUI v0.6.0, the toolkit drawn from Blender. A first-class module is a
module you can pass as a value. These bindings use first-class modules for widgets and OCaml types
for their input and output.

The first implementation covers one window, basic layout, buttons, checkboxes, sliders, and progress
bars. It also draws to an image without a display. The build and tests run on Linux. This is not a
binding for the full BUI API.

- [Build the C kit and the OCaml bindings](docs/build.md)
- [Read the design and ownership rules](docs/design.md)
- [Find widgets and their parameters](docs/widgets.md)
- [Run and adapt the examples](docs/examples.md)

Upstream [BUI uses GPL-3.0-or-later](https://github.com/ppmpreetham/BUI/tree/v0.6.0#45-license-and-credits).
Review its terms before you distribute a program that includes BUI.
