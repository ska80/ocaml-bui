# BUI for OCaml 5

Build a user interface with BUI v0.6.0, the toolkit drawn from Blender. A first-class module is a
module you can pass as a value. These bindings use first-class modules for widgets and OCaml types
for their input and output.

The bindings cover one window, layouts such as grids and scroll views, and common controls. These
include tabs, collapsible panels, list views, color swatches, and text inputs. You can also draw to
an image without a display. The build and tests run on Linux. This is not a binding for the full BUI
API.

Use OCaml 5.5.2 or a newer OCaml 5 release. Use Dune 3.25.0 or later.

- [Build the C kit and the OCaml bindings](docs/build.md)
- [Read the design and ownership rules](docs/design.md)
- [Keep widget identity as lists change](docs/identity.md)
- [Find widgets and their parameters](docs/widgets.md)
- [Run and adapt the examples](docs/examples.md)
- [Measure offscreen updates and rendering](docs/benchmarks.md)

## License

The OCaml bindings use the [GNU General Public License, version 3 or later](LICENSE).  [BUI v0.6.0
uses the same license](https://github.com/ppmpreetham/BUI/tree/v0.6.0#45-license-and-credits).
Review BUI's license and third-party notices before you distribute a program that includes BUI.
